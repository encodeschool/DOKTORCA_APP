package com.salomat.health.notification;

import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * In-app notifications. Push (Firebase), email and SMS are added later by
 * extending send() with more channels.
 */
@Service
public class NotificationService {
    private final NotificationRepository repository;

    public NotificationService(NotificationRepository repository) { this.repository = repository; }

    public void send(UUID userId, String type, String title, String body) {
        Notification n = new Notification();
        n.setUserId(userId);
        n.setType(type);
        n.setTitle(title);
        n.setBody(body);
        repository.save(n);
    }
}
