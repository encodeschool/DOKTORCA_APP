package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.VerificationPurpose;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "sms_verification_challenges")
public class SmsVerificationChallenge {
    @Id
    private UUID id = UUID.randomUUID();
    @Column(nullable = false)
    private String email;
    @Column(name = "phone_number", nullable = false)
    private String phoneNumber;
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private VerificationPurpose purpose;
    @Column(name = "code_hash", nullable = false)
    private String codeHash;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();
    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
    @Column(nullable = false)
    private int attempts;
    @Column(name = "verified_at")
    private Instant verifiedAt;
    @Column(name = "ticket_hash")
    private String ticketHash;
    @Column(name = "ticket_expires_at")
    private Instant ticketExpiresAt;
    @Column(name = "consumed_at")
    private Instant consumedAt;
}
