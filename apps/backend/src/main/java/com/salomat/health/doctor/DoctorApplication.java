package com.salomat.health.doctor;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "doctor_applications")
public class DoctorApplication {
    public enum Status { PENDING, APPROVED }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "user_id", nullable = false, unique = true)
    private UUID userId;
    @Column(nullable = false)
    private String specialization;
    @Column(name = "clinic_name", nullable = false)
    private String clinicName;
    private String address;
    private String city;
    private double latitude;
    private double longitude;
    @Column(name = "experience_years", nullable = false)
    private int experienceYears;
    @Column(name = "consultation_price", nullable = false)
    private BigDecimal consultationPrice;
    private String languages;
    @Column(name = "online_available", nullable = false)
    private boolean onlineAvailable;
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Status status = Status.PENDING;
    @Column(name = "submitted_at", nullable = false)
    private Instant submittedAt = Instant.now();
    @Column(name = "reviewed_at")
    private Instant reviewedAt;
}
