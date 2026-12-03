package com.salomat.health.consent;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

/** A patient allows one doctor to see some parts of their data until a date. */
@Getter
@Setter
@Entity
@Table(name = "consents")
public class Consent {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "owner_id") private UUID ownerId;
    @Column(name = "grantee_id") private UUID granteeId;
    private String scopes;                       // comma separated, e.g. TIMELINE,PRESCRIPTIONS
    @Column(name = "expires_at") private Instant expiresAt;
    @Column(name = "revoked_at") private Instant revokedAt;
    @Column(name = "created_at") private Instant createdAt = Instant.now();

    public boolean isActive() { return revokedAt == null && expiresAt.isAfter(Instant.now()); }
}
