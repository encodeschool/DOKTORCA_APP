package com.salomat.health.notification;

import com.salomat.health.realtime.RealtimeEventHub;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** Stores notifications, streams them to connected clients and dispatches optional FCM push. */
@Service
public class NotificationService {
    private final NotificationRepository repository;
    private final RealtimeEventHub events;
    private final FirebasePushService push;

    public NotificationService(NotificationRepository repository,
                                RealtimeEventHub events,
                                FirebasePushService push) {
        this.repository = repository;
        this.events = events;
        this.push = push;
    }

    public void send(UUID userId, String type, String title, String body) {
        send(userId, type, title, body, body);
    }

    public void send(UUID userId, String type, String title, String body, String pushBody) {
        Notification n = new Notification();
        n.setUserId(userId);
        n.setType(type);
        n.setTitle(title);
        n.setBody(body);
        Notification saved = repository.save(n);
        events.afterCommit(() -> {
            events.publish(saved.getUserId(), "notification", saved);
            push.send(saved, pushBody);
        });
    }
}
