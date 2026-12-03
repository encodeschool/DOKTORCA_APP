package com.salomat.health.messaging;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.common.BusinessException;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * Secure patient-doctor messaging. Two people can chat only if one is a doctor who has an
 * appointment with the other, so strangers cannot message patients.
 * The mobile app polls this endpoint; a WebSocket push channel can be added on top later.
 */
@RestController
@RequestMapping("/api/v1/messages")
public class MessageController {
    public record SendRequest(UUID recipientId, String body) {}
    public record Peer(UUID id, String fullName) {}

    private final MessageRepository messages;
    private final AppointmentRepository appointments;
    private final NotificationService notifications;
    private final Users users;

    public MessageController(MessageRepository messages, AppointmentRepository appointments,
                             NotificationService notifications, Users users) {
        this.messages = messages;
        this.appointments = appointments;
        this.notifications = notifications;
        this.users = users;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Message send(Principal me, @RequestBody SendRequest req) {
        User sender = users.require(me.getName());
        User recipient = users.require(req.recipientId());
        assertRelationship(sender.getId(), recipient.getId());
        if (req.body() == null || req.body().isBlank() || req.body().length() > 2000) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Message must be 1-2000 characters");
        }
        var m = new Message();
        m.setSenderId(sender.getId());
        m.setRecipientId(recipient.getId());
        m.setBody(req.body().trim());
        messages.save(m);
        notifications.send(recipient.getId(), "MESSAGE", "New message from " + sender.getFullName(), null);
        return m;
    }

    @GetMapping("/with/{peerId}")
    @Transactional(readOnly = true)
    public List<Message> conversation(Principal me, @PathVariable UUID peerId) {
        UUID mine = users.require(me.getName()).getId();
        assertRelationship(mine, peerId);
        return messages.conversation(mine, peerId);
    }

    @GetMapping("/peers")
    @Transactional(readOnly = true)
    public List<Peer> peers(Principal me) {
        return messages.peersOf(users.require(me.getName()).getId()).stream()
                .map(id -> new Peer(id, users.require(id).getFullName())).toList();
    }

    private void assertRelationship(UUID a, UUID b) {
        if (!appointments.existsByPatientIdAndDoctorUserId(a, b) && !appointments.existsByPatientIdAndDoctorUserId(b, a)) {
            throw new BusinessException(HttpStatus.FORBIDDEN, "NO_RELATIONSHIP", "You can only message your doctor or patient");
        }
    }
}
