package com.salomat.health.prescription;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "prescriptions")
public class Prescription {
    @Embeddable
    public record Item(String name, String dose, String frequency, String duration, String instructions) {}

    @Id private UUID id = UUID.randomUUID();
    @Column(name = "patient_id") private UUID patientId;
    @Column(name = "doctor_id") private Long doctorId;
    @Column(name = "appointment_id") private UUID appointmentId;
    private String notes;
    /** SHA-256 of the prescription content. Lets anyone detect later edits. */
    private String signature;
    @Column(name = "issued_at") private Instant issuedAt = Instant.now();

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "prescription_items", joinColumns = @JoinColumn(name = "prescription_id"))
    private List<Item> items = new ArrayList<>();
}
