package com.salomat.health.messaging;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.common.BusinessException;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.realtime.RealtimeEventHub;
import com.salomat.health.storage.FileStorage;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.io.InputStream;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

class MessageControllerTest {
    private final MessageRepository messages = mock(MessageRepository.class);
    private final AppointmentRepository appointments = mock(AppointmentRepository.class);
    private final NotificationService notifications = mock(NotificationService.class);
    private final RealtimeEventHub events = mock(RealtimeEventHub.class);
    private final FileStorage storage = mock(FileStorage.class);
    private final Users users = mock(Users.class);
    private final UUID senderId = UUID.randomUUID();
    private final UUID recipientId = UUID.randomUUID();
    private final User sender = user(senderId, "doctor@example.com");
    private final User recipient = user(recipientId, "patient@example.com");
    private final MessageController controller = new MessageController(
            messages, appointments, notifications, events, storage, users);

    @BeforeEach
    void setUp() throws Exception {
        when(users.require(sender.getEmail())).thenReturn(sender);
        when(users.require(recipientId)).thenReturn(recipient);
        when(appointments.existsByPatientIdAndDoctorUserId(senderId, recipientId)).thenReturn(true);
        when(storage.save(any())).thenReturn("5de6a25f-d5ed-49bc-8be8-f55cd798b196");
        when(messages.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
    }

    @Test
    void rejectsUnsupportedMediaBeforeSaving() throws Exception {
        var file = new MockMultipartFile("file", "report.pdf", "application/pdf", new byte[]{1});

        assertThrows(BusinessException.class,
                () -> controller.sendMedia(() -> sender.getEmail(), recipientId, null, file));

        verifyNoInteractions(storage, messages, notifications);
    }

    @Test
    void rejectsMediaWhoseBytesDoNotMatchItsDeclaredType() throws Exception {
        var file = new MockMultipartFile("file", "photo.png", "image/png", new byte[]{1, 2, 3});

        assertThrows(BusinessException.class,
                () -> controller.sendMedia(() -> sender.getEmail(), recipientId, null, file));

        verifyNoInteractions(storage, messages, notifications);
    }

    @Test
    void storesAllowedMediaAndReturnsOnlyAuthorizedMediaPath() throws Exception {
        byte[] pngHeader = {(byte) 0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a};
        var file = new MockMultipartFile("file", "scan.png", "image/png", pngHeader);

        MessageController.MessageResponse response =
                controller.sendMedia(() -> sender.getEmail(), recipientId, "Please review", file);

        assertEquals("image/png", response.mediaType());
        assertEquals("scan.png", response.mediaName());
        assertEquals("/api/v1/messages/" + response.id() + "/media", response.mediaUrl());
        verify(storage).save(any(InputStream.class));
        verify(notifications).send(recipientId, "MESSAGE", "New message from " + sender.getFullName(), null);
    }

    @Test
    void hidesAttachmentFromNonParticipants() {
        UUID outsiderId = UUID.randomUUID();
        User outsider = user(outsiderId, "outsider@example.com");
        when(users.require(outsider.getEmail())).thenReturn(outsider);
        Message message = new Message();
        message.setSenderId(senderId);
        message.setRecipientId(recipientId);
        when(messages.findById(any())).thenReturn(Optional.of(message));

        BusinessException error = assertThrows(BusinessException.class,
                () -> controller.media(() -> outsider.getEmail(), UUID.randomUUID()));

        assertEquals("MESSAGE_NOT_FOUND", error.getCode());
        verifyNoInteractions(storage);
    }

    private static User user(UUID id, String email) {
        User user = new User();
        user.setId(id);
        user.setEmail(email);
        user.setFullName(email.substring(0, email.indexOf('@')));
        return user;
    }
}
