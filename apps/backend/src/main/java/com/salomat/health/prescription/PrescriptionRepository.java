package com.salomat.health.prescription;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PrescriptionRepository extends JpaRepository<Prescription, UUID> {
    List<Prescription> findByPatientIdOrderByIssuedAtDesc(UUID patientId);
    Optional<Prescription> findByAppointmentId(UUID appointmentId);
}
