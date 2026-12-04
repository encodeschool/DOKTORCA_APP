package com.salomat.health.auth;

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
@Table(name = "sms_gateway_jobs")
public class SmsGatewayJob {
    public enum Status { QUEUED, CLAIMED, FAILED }

    @Id
    private UUID id = UUID.randomUUID();
    @Column(name = "phone_number", nullable = false)
    private String phoneNumber;
    @Column(nullable = false, columnDefinition = "text")
    private String message;
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Status status = Status.QUEUED;
    @Column(nullable = false)
    private int attempts;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();
    @Column(name = "available_at", nullable = false)
    private Instant availableAt = Instant.now();
    @Column(name = "claimed_at")
    private Instant claimedAt;
}
