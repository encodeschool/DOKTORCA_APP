package com.salomat.health.messaging;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "messages")
public class Message {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "sender_id") private UUID senderId;
    @Column(name = "recipient_id") private UUID recipientId;
    private String body;
    @Column(name = "is_read") private boolean read;
    @Column(name = "sent_at") private Instant sentAt = Instant.now();
}
