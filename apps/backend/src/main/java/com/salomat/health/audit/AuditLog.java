package com.salomat.health.audit;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "audit_logs")
public class AuditLog {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "actor_id") private UUID actorId;
    @Column(name = "actor_email") private String actorEmail;
    private String action;
    @Column(name = "subject_owner_id") private UUID subjectOwnerId;
    private String resource;
    @Column(name = "created_at") private Instant createdAt = Instant.now();
}
