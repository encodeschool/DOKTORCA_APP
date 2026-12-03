package com.salomat.health.review;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "reviews")
public class Review {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "appointment_id") private UUID appointmentId;
    @Column(name = "patient_id") private UUID patientId;
    @Column(name = "doctor_id") private Long doctorId;
    private int rating;
    private String comment;
    @Column(name = "created_at") private Instant createdAt = Instant.now();
}
