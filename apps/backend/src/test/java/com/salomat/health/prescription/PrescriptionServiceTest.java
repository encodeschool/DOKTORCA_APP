package com.salomat.health.prescription;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.salomat.health.appointment.Appointment;
import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.timeline.TimelineService;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class PrescriptionServiceTest {
    private final PrescriptionRepository repository = mock(PrescriptionRepository.class);
    private final DoctorRepository doctors = mock(DoctorRepository.class);
    private final AppointmentRepository appointments = mock(AppointmentRepository.class);
    private final Users users = mock(Users.class);
    private final NotificationService notifications = mock(NotificationService.class);
    private final TimelineService timeline = mock(TimelineService.class);
    private final PrescriptionService service = new PrescriptionService(
            repository, doctors, appointments, users, notifications, timeline);

    @Test
    void appointmentPrescriptionIsLinkedAndSentToPatientTimeline() {
        UUID doctorUserId = UUID.randomUUID();
        UUID patientId = UUID.randomUUID();
        UUID appointmentId = UUID.randomUUID();
        User doctorUser = new User();
        doctorUser.setId(doctorUserId);
        User patient = new User();
        patient.setId(patientId);
        Doctor doctor = doctor(doctorUserId);
        Appointment appointment = new Appointment();
        appointment.setId(appointmentId);
        appointment.setPatient(patient);
        appointment.setDoctor(doctor);
        appointment.setStatus(AppointmentStatus.COMPLETED);
        FamilyMember familyMember = new FamilyMember();
        familyMember.setId(UUID.randomUUID());
        familyMember.setOwnerId(patientId);
        familyMember.setFullName("Family Patient");
        familyMember.setRelation(FamilyMember.Relation.CHILD);
        appointment.setFamilyMember(familyMember);
        when(users.require("doctor@example.com")).thenReturn(doctorUser);
        when(doctors.findByUserId(doctorUserId)).thenReturn(Optional.of(doctor));
        when(appointments.findById(appointmentId)).thenReturn(Optional.of(appointment));
        when(repository.save(any(Prescription.class))).thenAnswer(invocation -> invocation.getArgument(0));
        when(repository.findByAppointmentId(appointmentId)).thenReturn(Optional.empty());

        var prescription = service.createForAppointment("doctor@example.com", appointmentId,
                new PrescriptionService.CreateRequest(patientId, "After meals",
                        List.of(new Prescription.Item("Medicine", "10 mg", "Daily", "5 days", ""))));

        assertEquals(appointmentId, prescription.getAppointmentId());
        assertEquals(patientId, prescription.getPatientId());
        assertEquals(doctor.getId(), prescription.getDoctorId());
        verify(notifications).send(patientId, "PRESCRIPTION", "New prescription", "From Dr. Example");
        verify(timeline).record(eq(patientId), eq(familyMember.getId()), eq("PRESCRIPTION"),
                eq("Prescription from Dr. Example"), eq("Medicine"), any(Instant.class));
    }

    @Test
    void appointmentPrescriptionRejectsAppointmentsBelongingToAnotherDoctorOrPatient() {
        UUID doctorUserId = UUID.randomUUID();
        User doctorUser = new User();
        doctorUser.setId(doctorUserId);
        User anotherPatient = new User();
        anotherPatient.setId(UUID.randomUUID());
        Appointment appointment = new Appointment();
        appointment.setPatient(anotherPatient);
        appointment.setDoctor(doctor(doctorUserId));
        when(users.require("doctor@example.com")).thenReturn(doctorUser);
        when(doctors.findByUserId(doctorUserId)).thenReturn(Optional.of(doctor(doctorUserId)));
        when(appointments.findById(any())).thenReturn(Optional.of(appointment));

        assertThrows(BusinessException.class, () -> service.createForAppointment(
                "doctor@example.com", UUID.randomUUID(),
                new PrescriptionService.CreateRequest(UUID.randomUUID(), "", List.of(
                        new Prescription.Item("Medicine", "", "", "", "")))));

        verifyNoInteractions(repository, notifications, timeline);
    }

    private Doctor doctor(UUID doctorUserId) {
        Doctor doctor = new Doctor();
        doctor.setId(9L);
        doctor.setUserId(doctorUserId);
        doctor.setFullName("Dr. Example");
        return doctor;
    }
}
