package com.salomat.health.notification;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "notifications")
public class Notification {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "user_id") private UUID userId;
    private String type;
    private String title;
    private String body;
    @Column(name = "is_read") private boolean read;
    @Column(name = "created_at") private Instant createdAt = Instant.now();
}
