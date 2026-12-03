package com.salomat.health.prescription;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.timeline.TimelineService;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PrescriptionService {
    public record CreateRequest(UUID patientId, String notes, List<Prescription.Item> items) {}

    private final PrescriptionRepository repository;
    private final DoctorRepository doctors;
    private final AppointmentRepository appointments;
    private final Users users;
    private final NotificationService notifications;
    private final TimelineService timeline;

    public PrescriptionService(PrescriptionRepository repository, DoctorRepository doctors,
                               AppointmentRepository appointments, Users users,
                               NotificationService notifications, TimelineService timeline) {
        this.repository = repository;
        this.doctors = doctors;
        this.appointments = appointments;
        this.users = users;
        this.notifications = notifications;
        this.timeline = timeline;
    }

    @Transactional
    public Prescription create(String doctorEmail, CreateRequest req) {
        return create(doctorEmail, null, req);
    }

    @Transactional
    public Prescription createForAppointment(String doctorEmail, UUID appointmentId, CreateRequest req) {
        return create(doctorEmail, appointmentId, req);
    }

    @Transactional(readOnly = true)
    public Prescription findByAppointmentId(UUID appointmentId) {
        return repository.findByAppointmentId(appointmentId).orElse(null);
    }

    private Prescription create(String doctorEmail, UUID appointmentId, CreateRequest req) {
        User doctorUser = users.require(doctorEmail);
        Doctor doctor = doctors.findByUserId(doctorUser.getId()).orElseThrow(() ->
                new BusinessException(HttpStatus.FORBIDDEN, "NOT_A_DOCTOR", "No doctor profile for this account"));
        if (req.items() == null || req.items().isEmpty()) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Add at least one medication");
        }
        UUID memberId = null;
        if (appointmentId == null) {
            if (!appointments.existsByPatientIdAndDoctorUserId(req.patientId(), doctorUser.getId())) {
                throw new BusinessException(HttpStatus.FORBIDDEN, "NO_RELATIONSHIP", "This patient has no appointment with you");
            }
        } else {
            var appointment = appointments.findById(appointmentId)
                    .filter(a -> doctorUser.getId().equals(a.getDoctor().getUserId())
                            && req.patientId().equals(a.getPatient().getId()))
                    .orElseThrow(() -> new BusinessException(HttpStatus.FORBIDDEN,
                            "NO_RELATIONSHIP", "This appointment does not belong to you"));
            if (appointment.getFamilyMember() != null) {
                memberId = appointment.getFamilyMember().getId();
            }
            if (repository.findByAppointmentId(appointment.getId()).isPresent()) {
                throw new BusinessException(HttpStatus.CONFLICT, "PRESCRIPTION_EXISTS",
                        "A prescription has already been issued for this appointment");
            }
        }
        var p = new Prescription();
        p.setPatientId(req.patientId());
        p.setDoctorId(doctor.getId());
        p.setAppointmentId(appointmentId);
        p.setNotes(req.notes());
        p.setItems(req.items());
        p.setSignature(sign(p));
        repository.save(p);
        notifications.send(req.patientId(), "PRESCRIPTION", "New prescription", "From " + doctor.getFullName());
        timeline.record(req.patientId(), memberId, "PRESCRIPTION", "Prescription from " + doctor.getFullName(),
                req.items().stream().map(Prescription.Item::name).reduce((a, b) -> a + ", " + b).orElse(""), Instant.now());
        return p;
    }

    @Transactional(readOnly = true)
    public List<Prescription> mine(String email) {
        return repository.findByPatientIdOrderByIssuedAtDesc(users.require(email).getId());
    }

    private String sign(Prescription p) {
        try {
            String content = p.getPatientId() + "|" + p.getDoctorId() + "|" + p.getItems() + "|" + p.getNotes() + "|" + p.getIssuedAt();
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(content.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
