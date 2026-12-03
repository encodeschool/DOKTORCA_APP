package com.salomat.health.appointment;

import com.salomat.health.appointment.AppointmentDtos.*;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorService;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.family.FamilyService;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.prescription.Prescription;
import com.salomat.health.prescription.PrescriptionService;
import com.salomat.health.timeline.TimelineService;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.time.*;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AppointmentService {
    // Working hours used to build free slots. Per-doctor schedules are a future improvement.
    private static final LocalTime DAY_START = LocalTime.of(9, 0);
    private static final LocalTime DAY_END = LocalTime.of(17, 0);
    private static final Duration SLOT = Duration.ofMinutes(30);

    private final AppointmentRepository appointments;
    private final DoctorService doctors;
    private final FamilyService family;
    private final Users users;
    private final NotificationService notifications;
    private final TimelineService timeline;
    private final PrescriptionService prescriptions;
    private final ZoneId zone;

    public AppointmentService(AppointmentRepository appointments, DoctorService doctors, FamilyService family, Users users,
                              NotificationService notifications, TimelineService timeline,
                              PrescriptionService prescriptions,
                              @Value("${app.timezone}") String zone) {
        this.appointments = appointments;
        this.doctors = doctors;
        this.family = family;
        this.users = users;
        this.notifications = notifications;
        this.timeline = timeline;
        this.prescriptions = prescriptions;
        this.zone = ZoneId.of(zone);
    }

    /** Free 30-minute slots of a doctor on a date (past and booked times removed). */
    @Transactional(readOnly = true)
    public List<Instant> slots(Long doctorId, LocalDate date) {
        doctors.get(doctorId);
        Instant dayStart = date.atStartOfDay(zone).toInstant();
        var booked = appointments.findByDoctorIdAndStartsAtBetweenAndStatusNot(
                doctorId, dayStart, dayStart.plus(Duration.ofDays(1)), AppointmentStatus.CANCELLED)
                .stream().map(Appointment::getStartsAt).toList();
        List<Instant> free = new ArrayList<>();
        for (LocalTime t = DAY_START; t.isBefore(DAY_END); t = t.plus(SLOT)) {
            Instant slot = date.atTime(t).atZone(zone).toInstant();
            if (slot.isAfter(Instant.now()) && !booked.contains(slot)) free.add(slot);
        }
        return free;
    }

    @Transactional
    public AppointmentResponse book(String patientEmail, CreateAppointmentRequest req) {
        Doctor doctor = doctors.get(req.doctorId());
        if (!slots(doctor.getId(), req.startsAt().atZone(zone).toLocalDate()).contains(req.startsAt())) {
            throw new BusinessException(HttpStatus.CONFLICT, "SLOT_TAKEN", "This time is not available");
        }
        User patient = users.require(patientEmail);
        FamilyMember familyMember = req.memberId() == null ? null
                : family.requireOwned(patientEmail, req.memberId());
        var appointment = new Appointment();
        appointment.setPatient(patient);
        appointment.setFamilyMember(familyMember);
        appointment.setDoctor(doctor);
        appointment.setStartsAt(req.startsAt());
        appointment.setType(req.type());
        appointments.save(appointment);

        String when = req.startsAt().atZone(zone).toLocalDateTime().toString().replace('T', ' ');
        String forMember = familyMember != null && familyMember.getRelation() != FamilyMember.Relation.SELF
                ? " for " + familyMember.getFullName() : "";
        notifications.send(patient.getId(), "APPOINTMENT", "Appointment confirmed",
                doctor.getFullName() + forMember + " · " + when);
        if (doctor.getUserId() != null) {
            notifications.send(doctor.getUserId(), "APPOINTMENT", "New appointment",
                    patient.getFullName() + forMember + " · " + when);
        }
        timeline.record(patient.getId(), familyMember == null ? null : familyMember.getId(),
                "APPOINTMENT", "Appointment with " + doctor.getFullName(), doctor.getClinicName(), req.startsAt());
        return toResponse(appointment);
    }

    @Transactional(readOnly = true)
    public List<AppointmentResponse> mine(String patientEmail) {
        return appointments.findByPatientEmailIgnoreCaseOrderByStartsAtDesc(patientEmail).stream().map(this::toResponse).toList();
    }

    @Transactional(readOnly = true)
    public List<AppointmentResponse> forDoctor(String doctorEmail) {
        return appointments.findByDoctorUserIdOrderByStartsAtDesc(users.require(doctorEmail).getId())
                .stream().map(this::toResponse).toList();
    }

    @Transactional
    public void cancel(String patientEmail, UUID id) {
        var a = appointments.findById(id).filter(x -> x.getPatient().getEmail().equalsIgnoreCase(patientEmail))
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "APPOINTMENT_NOT_FOUND", "Appointment not found"));
        a.setStatus(AppointmentStatus.CANCELLED);
        if (a.getDoctor().getUserId() != null) {
            String forMember = bookedFor(a);
            notifications.send(a.getDoctor().getUserId(), "APPOINTMENT", "Appointment cancelled",
                    a.getPatient().getFullName() + forMember);
        }
    }

    @Transactional
    public AppointmentResponse startReview(String doctorEmail, UUID id) {
        var appointment = requireDoctorAppointment(doctorEmail, id);
        if (appointment.getStatus() == AppointmentStatus.IN_PROGRESS) {
            return toResponse(appointment);
        }
        if (appointment.getStatus() != AppointmentStatus.CONFIRMED) {
            throw new BusinessException(HttpStatus.CONFLICT, "APPOINTMENT_STATE_CONFLICT",
                    "Only a scheduled appointment can be started");
        }
        appointment.setStatus(AppointmentStatus.IN_PROGRESS);
        return toResponse(appointment);
    }

    /** Complete a doctor's own visit and persist its summary to the appointment and patient timeline. */
    @Transactional
    public AppointmentResponse complete(String doctorEmail, UUID id, VisitSummaryRequest request) {
        var a = requireDoctorAppointment(doctorEmail, id);
        if (a.getStatus() != AppointmentStatus.IN_PROGRESS) {
            throw new BusinessException(HttpStatus.CONFLICT, "APPOINTMENT_STATE_CONFLICT",
                    "Start the appointment review before completing it");
        }
        a.setVisitSummary(request.visitSummary().trim());
        a.setDiagnosis(trimToNull(request.diagnosis()));
        a.setTreatmentPlan(trimToNull(request.treatmentPlan()));
        a.setFollowUp(trimToNull(request.followUp()));
        Prescription issuedPrescription = null;
        if (request.prescription() != null && request.prescription().items() != null
                && !request.prescription().items().isEmpty()) {
            var items = request.prescription().items().stream()
                    .map(item -> new Prescription.Item(item.name().trim(), trimToNull(item.dose()),
                            trimToNull(item.frequency()), trimToNull(item.duration()),
                            trimToNull(item.instructions())))
                    .toList();
            issuedPrescription = prescriptions.createForAppointment(doctorEmail, a.getId(),
                    new PrescriptionService.CreateRequest(a.getPatient().getId(),
                            trimToNull(request.prescription().notes()), items));
        }
        a.setStatus(AppointmentStatus.COMPLETED);
        timeline.record(a.getPatient().getId(), a.getFamilyMember() == null ? null : a.getFamilyMember().getId(), "VISIT_SUMMARY",
                "Visit summary · " + a.getDoctor().getFullName(), visitSummaryDetails(a), Instant.now());
        notifications.send(a.getPatient().getId(), "APPOINTMENT", "Visit completed",
                "Your visit summary from " + a.getDoctor().getFullName() + " is available.");
        return toResponse(a, issuedPrescription);
    }

    private Appointment requireDoctorAppointment(String doctorEmail, UUID id) {
        UUID doctorUserId = users.require(doctorEmail).getId();
        return appointments.findById(id).filter(x -> doctorUserId.equals(x.getDoctor().getUserId()))
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND,
                        "APPOINTMENT_NOT_FOUND", "Appointment not found"));
    }

    private String visitSummaryDetails(Appointment appointment) {
        StringBuilder details = new StringBuilder("Checkup summary: ")
                .append(appointment.getVisitSummary());
        appendDetail(details, "Diagnosis", appointment.getDiagnosis());
        appendDetail(details, "Treatment plan", appointment.getTreatmentPlan());
        appendDetail(details, "Follow-up", appointment.getFollowUp());
        return details.toString();
    }

    private void appendDetail(StringBuilder details, String label, String value) {
        if (value != null) {
            details.append('\n').append(label).append(": ").append(value);
        }
    }

    private String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private String bookedFor(Appointment appointment) {
        FamilyMember member = appointment.getFamilyMember();
        return member != null && member.getRelation() != FamilyMember.Relation.SELF
                ? " · for " + member.getFullName() : "";
    }

    private AppointmentResponse toResponse(Appointment a) {
        return toResponse(a, prescriptions.findByAppointmentId(a.getId()));
    }

    private AppointmentResponse toResponse(Appointment a, Prescription prescription) {
        var prescriptionSummary = prescription == null ? null
                : new PrescriptionSummaryResponse(prescription.getId(), prescription.getNotes(),
                        prescription.getItems().stream().map(item -> new PrescriptionItemResponse(
                                item.name(), item.dose(), item.frequency(), item.duration(),
                                item.instructions())).toList(), prescription.getIssuedAt());
        return new AppointmentResponse(a.getId(), a.getDoctor().getId(), a.getDoctor().getUserId(),
                a.getPatient().getId(), a.getPatient().getFullName(), a.getPatient().getEmail(),
                a.getDoctor().getFullName(), a.getDoctor().getClinicName(), a.getStartsAt(),
                a.getType(), a.getStatus(), a.getVisitSummary(), a.getDiagnosis(),
                a.getTreatmentPlan(), a.getFollowUp(), prescriptionSummary,
                a.getFamilyMember() == null ? null : a.getFamilyMember().getId(),
                a.getFamilyMember() == null ? null : a.getFamilyMember().getFullName(),
                a.getFamilyMember() == null ? null : a.getFamilyMember().getRelation().name());
    }
}
