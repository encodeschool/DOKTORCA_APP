package com.salomat.health.notification;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "push_devices")
public class PushDevice {
    @Id
    private UUID id = UUID.randomUUID();
    @Column(name = "user_id", nullable = false)
    private UUID userId;
    @Column(nullable = false, unique = true, length = 4096)
    private String token;
    @Column(nullable = false, length = 20)
    private String platform;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();
}
