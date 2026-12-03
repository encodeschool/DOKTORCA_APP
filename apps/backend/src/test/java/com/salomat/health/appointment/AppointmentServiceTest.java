package com.salomat.health.appointment;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.appointment.AppointmentDtos.CreateAppointmentRequest;
import com.salomat.health.appointment.AppointmentDtos.PrescriptionItemRequest;
import com.salomat.health.appointment.AppointmentDtos.PrescriptionRequest;
import com.salomat.health.appointment.AppointmentDtos.VisitSummaryRequest;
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
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import com.salomat.health.common.BusinessException;
import org.springframework.http.HttpStatus;

class AppointmentServiceTest {
    private final AppointmentRepository appointments = mock(AppointmentRepository.class);
    private final DoctorService doctors = mock(DoctorService.class);
    private final FamilyService family = mock(FamilyService.class);
    private final Users users = mock(Users.class);
    private final NotificationService notifications = mock(NotificationService.class);
    private final TimelineService timeline = mock(TimelineService.class);
    private final PrescriptionService prescriptions = mock(PrescriptionService.class);
    private final AppointmentService service = new AppointmentService(
            appointments, doctors, family, users, notifications, timeline, prescriptions, "Asia/Tashkent");

    @Test
    void bookingForOwnedFamilyMemberStoresAndReturnsTheSelectedPerson() {
        User patient = new User();
        patient.setId(UUID.randomUUID());
        patient.setEmail("patient@example.com");
        patient.setFullName("Parent Example");

        Doctor doctor = new Doctor();
        doctor.setId(7L);
        doctor.setFullName("Dr. Example");
        doctor.setClinicName("Central Clinic");

        FamilyMember child = new FamilyMember();
        child.setId(UUID.randomUUID());
        child.setOwnerId(patient.getId());
        child.setFullName("Child Example");
        child.setRelation(FamilyMember.Relation.CHILD);

        Instant startsAt = LocalDate.now().plusDays(3).atTime(10, 0)
                .atZone(ZoneId.of("Asia/Tashkent")).toInstant();
        when(doctors.get(7L)).thenReturn(doctor);
        when(users.require("patient@example.com")).thenReturn(patient);
        when(family.requireOwned("patient@example.com", child.getId())).thenReturn(child);
        when(appointments.findByDoctorIdAndStartsAtBetweenAndStatusNot(
                eq(7L), any(Instant.class), any(Instant.class), eq(AppointmentStatus.CANCELLED)))
                .thenReturn(List.of());

        var result = service.book("patient@example.com",
                new CreateAppointmentRequest(7L, startsAt, AppointmentType.IN_PERSON, child.getId()));

        assertEquals(child.getId(), result.memberId());
        assertEquals("Child Example", result.memberName());
        assertEquals("CHILD", result.memberRelation());
        verify(timeline).record(eq(patient.getId()), eq(child.getId()), eq("APPOINTMENT"),
                eq("Appointment with Dr. Example"), eq("Central Clinic"), eq(startsAt));
        verify(notifications).send(patient.getId(), "APPOINTMENT", "Appointment confirmed",
                "Dr. Example for Child Example · " + startsAt.atZone(ZoneId.of("Asia/Tashkent"))
                        .toLocalDateTime().toString().replace('T', ' '));
    }

    @Test
    void bookingRejectsFamilyMemberNotOwnedByTheAccount() {
        User patient = new User();
        patient.setId(UUID.randomUUID());
        Doctor doctor = new Doctor();
        doctor.setId(7L);
        Instant startsAt = LocalDate.now().plusDays(3).atTime(10, 0)
                .atZone(ZoneId.of("Asia/Tashkent")).toInstant();
        when(doctors.get(7L)).thenReturn(doctor);
        when(users.require("patient@example.com")).thenReturn(patient);
        when(family.requireOwned(eq("patient@example.com"), any()))
                .thenThrow(new BusinessException(HttpStatus.NOT_FOUND, "MEMBER_NOT_FOUND", "Family member not found"));
        when(appointments.findByDoctorIdAndStartsAtBetweenAndStatusNot(
                eq(7L), any(Instant.class), any(Instant.class), eq(AppointmentStatus.CANCELLED)))
                .thenReturn(List.of());

        assertThrows(BusinessException.class, () -> service.book("patient@example.com",
                new CreateAppointmentRequest(7L, startsAt, AppointmentType.IN_PERSON, UUID.randomUUID())));

        verify(appointments, never()).save(any(Appointment.class));
        verifyNoInteractions(timeline);
    }

    @Test
    void startReviewMovesOnlyTheAssignedAppointmentIntoProgress() {
        User doctorUser = new User();
        doctorUser.setId(UUID.randomUUID());
        Appointment appointment = appointment(doctorUser, AppointmentStatus.CONFIRMED);
        when(users.require("doctor@example.com")).thenReturn(doctorUser);
        when(appointments.findById(appointment.getId())).thenReturn(Optional.of(appointment));

        var result = service.startReview("doctor@example.com", appointment.getId());

        assertEquals(AppointmentStatus.IN_PROGRESS, appointment.getStatus());
        assertEquals(appointment.getPatient().getId(), result.patientId());
        assertEquals("Patient Example", result.patientName());
    }

    @Test
    void completingReviewPersistsSummaryAndAddsPatientTimelineEntry() {
        User doctorUser = new User();
        doctorUser.setId(UUID.randomUUID());
        Appointment appointment = appointment(doctorUser, AppointmentStatus.IN_PROGRESS);
        FamilyMember child = new FamilyMember();
        child.setId(UUID.randomUUID());
        child.setFullName("Child Example");
        child.setRelation(FamilyMember.Relation.CHILD);
        appointment.setFamilyMember(child);
        when(users.require("doctor@example.com")).thenReturn(doctorUser);
        when(appointments.findById(appointment.getId())).thenReturn(Optional.of(appointment));
        VisitSummaryRequest summary = new VisitSummaryRequest(
                "Blood pressure checked; no acute concerns.", "Hypertension",
                "Continue prescribed medicine.", "Follow up in 2 weeks", null);

        var result = service.complete("doctor@example.com", appointment.getId(), summary);

        assertEquals(AppointmentStatus.COMPLETED, result.status());
        assertEquals(summary.visitSummary(), result.visitSummary());
        assertEquals(summary.diagnosis(), result.diagnosis());
        assertEquals(summary.treatmentPlan(), result.treatmentPlan());
        assertEquals(summary.followUp(), result.followUp());
        verify(timeline).record(eq(appointment.getPatient().getId()), eq(child.getId()),
                eq("VISIT_SUMMARY"), eq("Visit summary · Dr. Example"),
                contains("Follow-up: Follow up in 2 weeks"), any(Instant.class));
        verify(notifications).send(appointment.getPatient().getId(), "APPOINTMENT",
                "Visit completed", "Your visit summary from Dr. Example is available.");
        verifyNoInteractions(prescriptions);
    }

    @Test
    void completingReviewCanIssuePrescriptionForTheSameAppointment() {
        User doctorUser = new User();
        doctorUser.setId(UUID.randomUUID());
        Appointment appointment = appointment(doctorUser, AppointmentStatus.IN_PROGRESS);
        var medication = new PrescriptionItemRequest(
                "Amoxicillin", "500 mg", "Twice daily", "7 days", "Take after meals");
        VisitSummaryRequest summary = new VisitSummaryRequest(
                "Throat infection reviewed.", "Bacterial infection", "Start medication.",
                "Follow up if symptoms continue.",
                new PrescriptionRequest("Complete the full course.", List.of(medication)));
        Prescription issued = new Prescription();
        issued.setPatientId(appointment.getPatient().getId());
        issued.setDoctorId(appointment.getDoctor().getId());
        issued.setAppointmentId(appointment.getId());
        issued.setNotes("Complete the full course.");
        issued.setItems(List.of(new Prescription.Item(
                "Amoxicillin", "500 mg", "Twice daily", "7 days", "Take after meals")));
        when(users.require("doctor@example.com")).thenReturn(doctorUser);
        when(appointments.findById(appointment.getId())).thenReturn(Optional.of(appointment));
        when(prescriptions.createForAppointment(
                eq("doctor@example.com"), eq(appointment.getId()), any())).thenReturn(issued);

        var result = service.complete("doctor@example.com", appointment.getId(), summary);

        assertEquals(AppointmentStatus.COMPLETED, result.status());
        assertEquals(issued.getId(), result.prescription().id());
        assertEquals("Amoxicillin", result.prescription().items().get(0).name());
        verify(prescriptions).createForAppointment(
                eq("doctor@example.com"), eq(appointment.getId()), any());
    }

    private Appointment appointment(User doctorUser, AppointmentStatus status) {
        User patient = new User();
        patient.setId(UUID.randomUUID());
        patient.setEmail("patient@example.com");
        patient.setFullName("Patient Example");

        Doctor doctor = new Doctor();
        doctor.setId(7L);
        doctor.setUserId(doctorUser.getId());
        doctor.setFullName("Dr. Example");
        doctor.setClinicName("Central Clinic");

        Appointment appointment = new Appointment();
        appointment.setPatient(patient);
        appointment.setDoctor(doctor);
        appointment.setStatus(status);
        appointment.setStartsAt(Instant.now());
        return appointment;
    }
}
