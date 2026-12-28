package com.salomat.health.messaging;

import com.salomat.health.appointment.Appointment;
import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.common.BusinessException;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.realtime.RealtimeEventHub;
import com.salomat.health.storage.FileStorage;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import org.springframework.dao.DataAccessException;
import java.io.IOException;
import java.io.ByteArrayInputStream;
import java.security.Principal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/messages")
public class MessageController {
    private static final long MAX_MEDIA_BYTES = 10L * 1024 * 1024;
    private static final Set<String> ALLOWED_MEDIA_TYPES = Set.of(
            "image/jpeg", "image/png", "image/webp", "image/gif",
            "video/mp4", "video/webm", "video/quicktime");

    public record SendRequest(UUID recipientId, String body) {}
    public record Peer(UUID id, String fullName) {}
    public record MessageResponse(
            UUID id, UUID senderId, UUID recipientId, String body, boolean read, String mediaUrl,
            String mediaType, String mediaName, Long mediaSize, java.time.Instant sentAt) {}

    private final MessageRepository messages;
    private final AppointmentRepository appointments;
    private final NotificationService notifications;
    private final RealtimeEventHub events;
    private final FileStorage storage;
    private final Users users;

    public MessageController(MessageRepository messages, AppointmentRepository appointments,
                             NotificationService notifications, RealtimeEventHub events,
                             FileStorage storage, Users users) {
        this.messages = messages;
        this.appointments = appointments;
        this.notifications = notifications;
        this.events = events;
        this.storage = storage;
        this.users = users;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public MessageResponse send(Principal me, @RequestBody SendRequest req) {
        User sender = users.require(me.getName());
        User recipient = users.require(req.recipientId());
        assertRelationship(sender.getId(), recipient.getId());
        validateBody(req.body(), false);
        return saveMessage(sender, recipient, req.body(), null, null, null, null);
    }

    @PostMapping(path = "/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public MessageResponse sendMedia(Principal me, @RequestParam UUID recipientId,
                                    @RequestParam(required = false) String body,
                                    @RequestPart("file") MultipartFile file) throws IOException {
        User sender = users.require(me.getName());
        User recipient = users.require(recipientId);
        assertRelationship(sender.getId(), recipient.getId());
        validateBody(body, true);
        String contentType = normalizedMediaType(file.getContentType());
        if (file.isEmpty() || file.getSize() > MAX_MEDIA_BYTES
                || contentType == null || !ALLOWED_MEDIA_TYPES.contains(contentType)) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_MEDIA",
                    "Choose a photo or video smaller than 10 MB");
        }

        byte[] content = file.getBytes();
        if (!matchesMediaType(contentType, content)) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_MEDIA",
                    "The file content does not match its photo or video type");
        }
        String storageKey = storage.save(new ByteArrayInputStream(content));
        try {
            return saveMessage(sender, recipient, body, storageKey, contentType,
                    cleanName(file.getOriginalFilename()), file.getSize());
        } catch (DataAccessException error) {
            try {
                storage.delete(storageKey);
            } catch (IOException cleanupError) {
                error.addSuppressed(cleanupError);
            }
            throw error;
        }
    }

    @GetMapping("/with/{peerId}")
    @Transactional
    public List<MessageResponse> conversation(Principal me, @PathVariable UUID peerId) {
        UUID mine = users.require(me.getName()).getId();
        assertRelationship(mine, peerId);
        messages.markReadFromPeer(mine, peerId);
        return messages.conversation(mine, peerId).stream().map(this::response).toList();
    }

    @GetMapping("/peers")
    @Transactional(readOnly = true)
    public List<Peer> peers(Principal me) {
        User mine = users.require(me.getName());
        LinkedHashMap<UUID, Peer> contacts = new LinkedHashMap<>();
        if (mine.getRole() == Role.DOCTOR) {
            appointments.findPatientsOfDoctor(mine.getId()).forEach(patient ->
                    contacts.putIfAbsent(patient.getId(), new Peer(patient.getId(), patient.getFullName())));
        } else {
            appointments.findByPatientEmailIgnoreCaseOrderByStartsAtDesc(mine.getEmail())
                    .stream()
                    .map(Appointment::getDoctor)
                    .filter(doctor -> doctor.getUserId() != null)
                    .forEach(doctor -> contacts.putIfAbsent(doctor.getUserId(),
                            new Peer(doctor.getUserId(), doctor.getFullName())));
        }
        messages.peersOf(mine.getId()).forEach(id -> contacts.computeIfAbsent(id,
                peerId -> {
                    User peer = users.require(peerId);
                    return new Peer(peerId, peer.getFullName());
                }));
        return List.copyOf(contacts.values());
    }

    @GetMapping("/{messageId}/media")
    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> media(Principal me, @PathVariable UUID messageId) throws IOException {
        UUID mine = users.require(me.getName()).getId();
        Message message = messages.findById(messageId)
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "MESSAGE_NOT_FOUND", "Message not found"));
        UUID peerId = mine.equals(message.getSenderId()) ? message.getRecipientId()
                : mine.equals(message.getRecipientId()) ? message.getSenderId() : null;
        if (peerId == null) {
            throw new BusinessException(HttpStatus.NOT_FOUND, "MESSAGE_NOT_FOUND", "Message not found");
        }
        assertRelationship(mine, peerId);
        if (message.getMediaStorageKey() == null) {
            throw new BusinessException(HttpStatus.NOT_FOUND, "MEDIA_NOT_FOUND", "Attachment not found");
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(message.getMediaType()))
                .contentLength(message.getMediaSize())
                .cacheControl(CacheControl.noStore())
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        ContentDisposition.inline().filename(message.getMediaName()).build().toString())
                .body(storage.load(message.getMediaStorageKey()));
    }

    private MessageResponse saveMessage(User sender, User recipient, String body,
                                        String storageKey, String mediaType, String mediaName,
                                        Long mediaSize) {
        Message message = new Message();
        message.setSenderId(sender.getId());
        message.setRecipientId(recipient.getId());
        message.setBody(body == null ? "" : body.trim());
        message.setMediaStorageKey(storageKey);
        message.setMediaType(mediaType);
        message.setMediaName(mediaName);
        message.setMediaSize(mediaSize);
        Message saved = messages.save(message);
        MessageResponse response = response(saved);
        events.afterCommit(() -> {
            events.publish(sender.getId(), "message", response);
            events.publish(recipient.getId(), "message", response);
        });
        notifications.send(recipient.getId(), "MESSAGE", "New message from " + sender.getFullName(), null);
        return response;
    }

    private MessageResponse response(Message message) {
        String mediaUrl = message.getMediaStorageKey() == null
                ? null : "/api/v1/messages/" + message.getId() + "/media";
        return new MessageResponse(message.getId(), message.getSenderId(), message.getRecipientId(),
                message.getBody(), message.isRead(), mediaUrl, message.getMediaType(),
                message.getMediaName(), message.getMediaSize(), message.getSentAt());
    }

    private void assertRelationship(UUID a, UUID b) {
        if (!appointments.existsByPatientIdAndDoctorUserId(a, b)
                && !appointments.existsByPatientIdAndDoctorUserId(b, a)) {
            throw new BusinessException(HttpStatus.FORBIDDEN, "NO_RELATIONSHIP",
                    "You can only message your doctor or patient");
        }
    }

    private void validateBody(String body, boolean mediaAllowed) {
        boolean blank = body == null || body.isBlank();
        if ((!mediaAllowed && blank) || (body != null && body.length() > 2000)) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                    mediaAllowed ? "Add a caption of up to 2000 characters or attach a file"
                            : "Message must be 1-2000 characters");
        }
    }

    private String normalizedMediaType(String type) {
        if (type == null) return null;
        return type.split(";", 2)[0].trim().toLowerCase(Locale.ROOT);
    }

    private boolean matchesMediaType(String type, byte[] data) {
        return switch (type) {
            case "image/jpeg" -> startsWith(data, 0xff, 0xd8, 0xff);
            case "image/png" -> startsWith(data, 0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a);
            case "image/webp" -> data.length >= 12 && asciiAt(data, 0, "RIFF") && asciiAt(data, 8, "WEBP");
            case "image/gif" -> asciiAt(data, 0, "GIF87a") || asciiAt(data, 0, "GIF89a");
            case "video/mp4" -> data.length >= 8 && asciiAt(data, 4, "ftyp");
            case "video/quicktime" -> data.length >= 12 && asciiAt(data, 4, "ftyp") && asciiAt(data, 8, "qt  ");
            case "video/webm" -> startsWith(data, 0x1a, 0x45, 0xdf, 0xa3);
            default -> false;
        };
    }

    private boolean startsWith(byte[] data, int... signature) {
        if (data.length < signature.length) return false;
        for (int i = 0; i < signature.length; i++) {
            if ((data[i] & 0xff) != signature[i]) return false;
        }
        return true;
    }

    private boolean asciiAt(byte[] data, int offset, String value) {
        if (data.length < offset + value.length()) return false;
        for (int i = 0; i < value.length(); i++) {
            if (data[offset + i] != (byte) value.charAt(i)) return false;
        }
        return true;
    }

    private String cleanName(String name) {
        String base = name == null ? "attachment" : name.replaceAll("[^A-Za-z0-9._ -]", "_");
        return base.length() > 120 ? base.substring(0, 120) : base;
    }
}
