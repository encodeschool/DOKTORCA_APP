package com.salomat.health.appointment;

import com.salomat.health.doctor.Doctor;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.user.User;
import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "appointments")
public class Appointment {
    @Id
    private UUID id = UUID.randomUUID();
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "patient_id")
    private User patient;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "member_id")
    private FamilyMember familyMember;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;
    @Column(name = "starts_at", nullable = false)
    private Instant startsAt;
    @Enumerated(EnumType.STRING)
    private AppointmentType type;
    @Enumerated(EnumType.STRING)
    private AppointmentStatus status = AppointmentStatus.CONFIRMED;
    @Column(name = "visit_summary")
    private String visitSummary;
    private String diagnosis;
    @Column(name = "treatment_plan")
    private String treatmentPlan;
    @Column(name = "follow_up")
    private String followUp;
    @Column(name = "reminder_sent")
    private boolean reminderSent;
    @Column(name = "created_at")
    private Instant createdAt = Instant.now();
}
