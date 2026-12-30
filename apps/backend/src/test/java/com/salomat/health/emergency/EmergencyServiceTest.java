package com.salomat.health.emergency;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

import com.salomat.health.appointment.Appointment;
import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.audit.AuditService;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;

@ExtendWith(MockitoExtension.class)
class EmergencyServiceTest {
    @Mock private EmergencyProfileRepository profiles;
    @Mock private Users users;
    @Mock private AuditService audit;
    @Mock private NotificationService notifications;
    @Mock private AppointmentRepository appointments;
    @Mock private DoctorRepository doctors;

    private EmergencyService service;
    private User patient;
    private User admin;
    private User superAdmin;
    private User doctorUser;
    private User nearestDoctorUser;
    private User secondNearestDoctorUser;

    @BeforeEach
    void setUp() {
        service = new EmergencyService(profiles, users, audit, notifications, appointments, doctors);
        patient = user("Test Patient", Role.PATIENT);
        patient.setEmail("patient@example.test");
        patient.setPhoneNumber("+998901234567");
        admin = user("Admin", Role.ADMIN);
        superAdmin = user("Super Admin", Role.SUPER_ADMIN);
        doctorUser = user("Dr. Visited", Role.DOCTOR);
        nearestDoctorUser = user("Dr. Nearby", Role.DOCTOR);
        secondNearestDoctorUser = user("Dr. Nearby 2", Role.DOCTOR);
        when(users.require("patient@example.test")).thenReturn(patient);
    }

    @Test
    void sendsTestToAdminsAndMostRecentlyVisitedDoctorAndReturnsTheirNames() {
        stubAdmins(admin, superAdmin);
        stubLastVisitedDoctor();

        var result = service.sendSosTest("patient@example.test");

        assertEquals(List.of(
                new EmergencyService.SosRecipient(
                        "Admin", Role.ADMIN, EmergencyService.RecipientSource.ADMIN),
                new EmergencyService.SosRecipient(
                        "Super Admin", Role.SUPER_ADMIN, EmergencyService.RecipientSource.ADMIN),
                new EmergencyService.SosRecipient(
                        "Dr. Visited", Role.DOCTOR, EmergencyService.RecipientSource.LAST_VISITED_DOCTOR)),
                result.recipients());
        verifyTestNotification(admin);
        verifyTestNotification(superAdmin);
        verifyTestNotification(doctorUser);
    }

    @Test
    void sendsPhysicalSosAlertToNearestDoctorsAndLastVisitedDoctor() {
        stubAdmins(admin, superAdmin);
        Doctor nearestDoctor = new Doctor();
        nearestDoctor.setUserId(nearestDoctorUser.getId());
        Doctor secondNearestDoctor = new Doctor();
        secondNearestDoctor.setUserId(secondNearestDoctorUser.getId());
        when(doctors.findNearestDoctorsWithAccounts(41.31, 69.24, 50_000, 3))
                .thenReturn(List.of(nearestDoctor, secondNearestDoctor));
        when(users.require(nearestDoctorUser.getId())).thenReturn(nearestDoctorUser);
        when(users.require(secondNearestDoctorUser.getId())).thenReturn(secondNearestDoctorUser);
        stubLastVisitedDoctor();
        when(profiles.findById(patient.getId())).thenReturn(Optional.of(emergencyProfile()));

        var result = service.sendSos("patient@example.test", new EmergencyService.SosRequest(41.31, 69.24));

        assertEquals(5, result.recipients().size());
        assertEquals(
                EmergencyService.RecipientSource.NEAREST_DOCTOR,
                result.recipients().get(2).source());
        assertEquals(
                EmergencyService.RecipientSource.NEAREST_DOCTOR,
                result.recipients().get(3).source());
        assertEquals(
                EmergencyService.RecipientSource.LAST_VISITED_DOCTOR,
                result.recipients().get(4).source());
        verifyAlertNotification(admin, sosDetailsWithLocation());
        verifyAlertNotification(superAdmin, sosDetailsWithLocation());
        verifyAlertNotification(nearestDoctorUser, sosDetailsWithLocation());
        verifyAlertNotification(secondNearestDoctorUser, sosDetailsWithLocation());
        verifyAlertNotification(doctorUser, sosDetailsWithLocation());
    }

    @Test
    void fallsBackToLastVisitedDoctorWhenNoNearbyAccountDoctorExists() {
        stubAdmins(admin);
        when(doctors.findNearestDoctorsWithAccounts(41.31, 69.24, 50_000, 3))
                .thenReturn(List.of());
        stubLastVisitedDoctor();
        when(profiles.findById(patient.getId())).thenReturn(Optional.of(emergencyProfile()));

        var result = service.sendSos("patient@example.test", new EmergencyService.SosRequest(41.31, 69.24));

        assertEquals(2, result.recipients().size());
        assertEquals(
                EmergencyService.RecipientSource.LAST_VISITED_DOCTOR,
                result.recipients().get(1).source());
        verifyAlertNotification(admin, sosDetailsWithLocation());
        verifyAlertNotification(doctorUser, sosDetailsWithLocation());
    }

    @Test
    void doesNotSendDuplicateAlertWhenLastVisitedDoctorIsAlsoNearest() {
        stubAdmins(admin);
        Doctor doctor = new Doctor();
        doctor.setUserId(doctorUser.getId());
        when(doctors.findNearestDoctorsWithAccounts(41.31, 69.24, 50_000, 3))
                .thenReturn(List.of(doctor));
        when(profiles.findById(patient.getId())).thenReturn(Optional.of(emergencyProfile()));
        stubLastVisitedDoctor();

        var result = service.sendSos(
                "patient@example.test", new EmergencyService.SosRequest(41.31, 69.24));

        assertEquals(2, result.recipients().size());
        assertEquals(
                EmergencyService.RecipientSource.NEAREST_DOCTOR,
                result.recipients().get(1).source());
        verifyAlertNotification(admin, sosDetailsWithLocation());
        verifyAlertNotification(doctorUser, sosDetailsWithLocation());
    }

    @Test
    void stillNotifiesAdminsWhenThereIsNoCompletedDoctorVisit() {
        stubAdmins(admin);
        when(appointments
                .findFirstSelfVisitByPatientIdAndStatus(
                        patient.getId(), FamilyMember.Relation.SELF, AppointmentStatus.COMPLETED))
                .thenReturn(Optional.empty());

        var result = service.sendSosTest("patient@example.test");

        assertEquals(List.of(new EmergencyService.SosRecipient(
                        "Admin", Role.ADMIN, EmergencyService.RecipientSource.ADMIN)),
                result.recipients());
        verifyTestNotification(admin);
        verifyNoMoreInteractions(notifications);
    }

    @Test
    void reportsWhenNoAdminAccountCanReceiveTheSos() {
        stubAdmins();

        var exception = assertThrows(
                BusinessException.class,
                () -> service.sendSosTest("patient@example.test"));

        assertEquals("NO_ADMIN_RECIPIENTS", exception.getCode());
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, exception.getStatus());
        verifyNoInteractions(notifications);
        verifyNoMoreInteractions(appointments);
    }

    @Test
    void rejectsIncompleteLocationCoordinates() {
        var exception = assertThrows(
                BusinessException.class,
                () -> service.sendSos("patient@example.test", new EmergencyService.SosRequest(41.31, null)));

        assertEquals("INVALID_SOS_LOCATION", exception.getCode());
        assertEquals(HttpStatus.BAD_REQUEST, exception.getStatus());
        verifyNoInteractions(notifications);
    }

    private void stubAdmins(User... recipients) {
        when(users.findAllByRoleIn(List.of(Role.ADMIN, Role.SUPER_ADMIN)))
                .thenReturn(List.of(recipients));
    }

    private void stubLastVisitedDoctor() {
        when(appointments
                .findFirstSelfVisitByPatientIdAndStatus(
                        patient.getId(), FamilyMember.Relation.SELF, AppointmentStatus.COMPLETED))
                .thenReturn(Optional.of(appointmentFor(doctorUser)));
        when(users.require(doctorUser.getId())).thenReturn(doctorUser);
    }

    private void verifyTestNotification(User recipient) {
        verify(notifications).send(
                eq(recipient.getId()),
                eq("SOS_TEST"),
                eq("SOS TEST — not an emergency"),
                eq("A patient sent a BLE SOS test. This is a test; no emergency response is requested."),
                eq("A patient sent a BLE SOS test. This is a test; no emergency response is requested."));
    }

    private void verifyAlertNotification(User recipient, String body) {
        verify(notifications).send(
                eq(recipient.getId()),
                eq("SOS"),
                eq("SOS ALERT"),
                eq(body),
                eq("SOS alert. Open the app to view patient contact details and location."));
    }

    private static EmergencyProfile emergencyProfile() {
        EmergencyProfile profile = new EmergencyProfile();
        profile.setContacts("Sam +998 90 111 22 33");
        profile.setBloodGroup("O+");
        profile.setAllergies("Penicillin");
        profile.setMedications("Medication A");
        profile.setConditions("Condition B");
        return profile;
    }

    private static String sosDetailsWithLocation() {
        return String.join("\n",
                "Patient: Test Patient",
                "Username / login: patient@example.test",
                "Phone: +998901234567",
                "Emergency contacts: Sam +998 90 111 22 33",
                "Blood group: O+",
                "Allergies: Penicillin",
                "Medications: Medication A",
                "Conditions: Condition B",
                "Location: https://maps.google.com/?q=41.31,69.24 (41.31,69.24)");
    }

    private static User user(String name, Role role) {
        User user = new User();
        user.setId(UUID.randomUUID());
        user.setFullName(name);
        user.setRole(role);
        return user;
    }

    private static Appointment appointmentFor(User doctorUser) {
        Doctor doctor = new Doctor();
        doctor.setUserId(doctorUser.getId());
        Appointment appointment = new Appointment();
        appointment.setDoctor(doctor);
        return appointment;
    }
}
