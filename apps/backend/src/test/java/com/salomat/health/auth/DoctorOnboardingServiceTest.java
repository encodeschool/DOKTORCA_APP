package com.salomat.health.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.admin.AdminDtos.DoctorRequest;
import com.salomat.health.auth.AuthDtos.DoctorRegistrationRequest;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorApplication;
import com.salomat.health.doctor.DoctorApplicationRepository;
import com.salomat.health.doctor.DoctorInvitation;
import com.salomat.health.doctor.DoctorInvitationRepository;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyService;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;

class DoctorOnboardingServiceTest {
    private final UserRepository users = mock(UserRepository.class);
    private final DoctorRepository doctors = mock(DoctorRepository.class);
    private final DoctorApplicationRepository applications = mock(DoctorApplicationRepository.class);
    private final DoctorInvitationRepository invitations = mock(DoctorInvitationRepository.class);
    private final PasswordEncoder encoder = mock(PasswordEncoder.class);
    private final DoctorInvitationMailer mailer = mock(DoctorInvitationMailer.class);
    private final NotificationService notifications = mock(NotificationService.class);
    private final JwtService jwt = mock(JwtService.class);
    private final SmsVerificationService smsVerification = mock(SmsVerificationService.class);
    private final DoctorOnboardingService service = new DoctorOnboardingService(
            users, doctors, applications, invitations, encoder, mailer, notifications,
            jwt, smsVerification, "http://localhost:5174/");

    @Test
    void selfRegistrationCreatesPrivatePendingApplication() {
        when(users.existsByEmailIgnoreCase("doctor@example.com")).thenReturn(false);
        when(encoder.encode("securepass")).thenReturn("hashed-password");
        User admin = new User();
        admin.setId(UUID.randomUUID());
        admin.setRole(Role.ADMIN);
        when(users.findAllByRoleIn(List.of(Role.ADMIN, Role.SUPER_ADMIN))).thenReturn(List.of(admin));
        DoctorRegistrationRequest request = applicationRequest();

        var receipt = service.registerDoctor(request);

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        ArgumentCaptor<DoctorApplication> applicationCaptor = ArgumentCaptor.forClass(DoctorApplication.class);
        verify(users).save(userCaptor.capture());
        verify(applications).save(applicationCaptor.capture());
        verify(smsVerification).consume("verified-ticket", "doctor@example.com",
                "+998901234567", AuthDtos.VerificationPurpose.DOCTOR);
        assertEquals(Role.DOCTOR_PENDING, userCaptor.getValue().getRole());
        assertEquals("doctor@example.com", userCaptor.getValue().getEmail());
        assertEquals("+998901234567", userCaptor.getValue().getPhoneNumber());
        assertEquals(userCaptor.getValue().getId(), applicationCaptor.getValue().getUserId());
        assertEquals(DoctorApplication.Status.PENDING, applicationCaptor.getValue().getStatus());
        assertEquals("PENDING", receipt.status());
        verify(notifications).send(admin.getId(), "DOCTOR_APPLICATION",
                "New doctor application", "Dr. Example · Cardiology");
        verify(doctors, never()).save(any(Doctor.class));
        verify(mailer, never()).sendSetupLink(anyString(), anyString(), anyString());
    }

    @Test
    void pendingApplicantCannotLogInBeforeApproval() {
        User user = new User();
        user.setEmail("doctor@example.com");
        user.setPasswordHash("stored-hash");
        user.setRole(Role.DOCTOR_PENDING);
        when(users.findByEmailIgnoreCase("doctor@example.com")).thenReturn(Optional.of(user));
        when(encoder.matches("securepass", "stored-hash")).thenReturn(true);
        AuthService auth = new AuthService(users, encoder, jwt, mock(FamilyService.class),
                mock(SmsVerificationService.class));

        BusinessException error = assertThrows(BusinessException.class,
                () -> auth.login(new AuthDtos.LoginRequest("doctor@example.com", "securepass")));

        assertEquals(HttpStatus.FORBIDDEN, error.getStatus());
        assertEquals("DOCTOR_APPROVAL_PENDING", error.getCode());
    }

    @Test
    void approvalLinksApplicantToPublicDoctorProfileAndEnablesDoctorRole() {
        UUID userId = UUID.randomUUID();
        User user = new User();
        user.setId(userId);
        user.setFullName("Dr. Example");
        user.setRole(Role.DOCTOR_PENDING);
        DoctorApplication application = new DoctorApplication();
        application.setId(41L);
        application.setUserId(userId);
        application.setSpecialization("Cardiology");
        application.setClinicName("Central Clinic");
        application.setLatitude(41.3111);
        application.setLongitude(69.2797);
        application.setExperienceYears(8);
        application.setConsultationPrice(new BigDecimal("125000.00"));
        when(applications.findByIdAndStatusForUpdate(41L, DoctorApplication.Status.PENDING))
                .thenReturn(Optional.of(application));
        when(users.findById(userId)).thenReturn(Optional.of(user));
        when(doctors.save(any(Doctor.class))).thenAnswer(invocation -> {
            Doctor doctor = invocation.getArgument(0);
            doctor.setId(17L);
            return doctor;
        });

        var result = service.approveApplication(41L);

        ArgumentCaptor<Doctor> doctorCaptor = ArgumentCaptor.forClass(Doctor.class);
        verify(doctors).save(doctorCaptor.capture());
        assertEquals(userId, doctorCaptor.getValue().getUserId());
        assertEquals(Role.DOCTOR, user.getRole());
        assertEquals(DoctorApplication.Status.APPROVED, application.getStatus());
        assertEquals(17L, result.id());
    }

    @Test
    void expiredOrUsedInvitationCannotSetPassword() {
        DoctorInvitation invitation = new DoctorInvitation();
        invitation.setUserId(UUID.randomUUID());
        invitation.setExpiresAt(Instant.now().minusSeconds(1));
        when(invitations.findByTokenHashForUpdate(anyString())).thenReturn(Optional.of(invitation));

        BusinessException error = assertThrows(BusinessException.class,
                () -> service.acceptInvitation(new AuthDtos.AcceptDoctorInvitationRequest("token", "securepass")));

        assertEquals(HttpStatus.GONE, error.getStatus());
        verify(users, never()).save(any(User.class));
    }

    @Test
    void acceptsInvitationOnceAndActivatesDoctorAccount() {
        UUID userId = UUID.randomUUID();
        User user = new User();
        user.setId(userId);
        user.setEmail("doctor@example.com");
        user.setRole(Role.DOCTOR_PENDING);
        Doctor doctor = new Doctor();
        doctor.setUserId(userId);
        DoctorInvitation invitation = new DoctorInvitation();
        invitation.setUserId(userId);
        invitation.setExpiresAt(Instant.now().plusSeconds(600));
        when(invitations.findByTokenHashForUpdate(anyString())).thenReturn(Optional.of(invitation));
        when(users.findById(userId)).thenReturn(Optional.of(user));
        when(doctors.findByUserId(userId)).thenReturn(Optional.of(doctor));
        when(encoder.encode("NewSecurePass123")).thenReturn("new-password-hash");
        when(jwt.accessToken("doctor@example.com", "DOCTOR")).thenReturn("access-token");
        when(jwt.refreshToken("doctor@example.com", "DOCTOR")).thenReturn("refresh-token");

        var result = service.acceptInvitation(
                new AuthDtos.AcceptDoctorInvitationRequest("one-time-token", "NewSecurePass123"));

        assertEquals("DOCTOR", result.role());
        assertEquals("access-token", result.accessToken());
        assertEquals(Role.DOCTOR, user.getRole());
        assertEquals("new-password-hash", user.getPasswordHash());
        assertNotNull(invitation.getUsedAt());
        verify(invitations).save(invitation);
        assertEquals(HttpStatus.GONE, assertThrows(BusinessException.class,
                () -> service.acceptInvitation(
                        new AuthDtos.AcceptDoctorInvitationRequest("one-time-token", "NewSecurePass123")))
                .getStatus());
    }

    @Test
    void adminInvitationStoresOnlyTokenHashAndSendsSetupLink() throws Exception {
        when(users.existsByEmailIgnoreCase("doctor@example.com")).thenReturn(false);
        when(encoder.encode(anyString())).thenReturn("random-password-hash");
        when(doctors.save(any(Doctor.class))).thenAnswer(invocation -> {
            Doctor doctor = invocation.getArgument(0);
            doctor.setId(29L);
            return doctor;
        });
        DoctorRequest request = new DoctorRequest("Dr. Example", "Cardiology", "Central Clinic",
                null, null, 41.3111, 69.2797, 8, new BigDecimal("125000.00"), null, false,
                "doctor@example.com");

        service.createDirectoryDoctor(request);

        ArgumentCaptor<DoctorInvitation> invitationCaptor = ArgumentCaptor.forClass(DoctorInvitation.class);
        ArgumentCaptor<String> urlCaptor = ArgumentCaptor.forClass(String.class);
        verify(invitations).save(invitationCaptor.capture());
        verify(mailer).sendSetupLink(org.mockito.ArgumentMatchers.eq("doctor@example.com"),
                org.mockito.ArgumentMatchers.eq("Dr. Example"), urlCaptor.capture());
        String setupUrl = urlCaptor.getValue();
        String token = setupUrl.substring(setupUrl.indexOf("token=") + "token=".length());
        String expectedHash = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(token.getBytes(StandardCharsets.UTF_8)));
        assertTrue(setupUrl.startsWith("http://localhost:5174/doctor-invitation?token="));
        assertEquals(expectedHash, invitationCaptor.getValue().getTokenHash());
        assertNotEquals(token, invitationCaptor.getValue().getTokenHash());
    }

    @Test
    void adminCanCreateDirectoryOnlyDoctorWithoutEmail() {
        when(doctors.save(any(Doctor.class))).thenAnswer(invocation -> {
            Doctor doctor = invocation.getArgument(0);
            doctor.setId(19L);
            return doctor;
        });
        DoctorRequest request = new DoctorRequest("Dr. Example", "Cardiology", "Central Clinic",
                null, null, 41.3111, 69.2797, 8, new BigDecimal("125000.00"), null, false, null);

        var result = service.createDirectoryDoctor(request);

        ArgumentCaptor<Doctor> doctorCaptor = ArgumentCaptor.forClass(Doctor.class);
        verify(doctors).save(doctorCaptor.capture());
        assertNull(doctorCaptor.getValue().getUserId());
        assertEquals(19L, result.id());
        verify(users, never()).save(any(User.class));
    }

    private DoctorRegistrationRequest applicationRequest() {
        return new DoctorRegistrationRequest(" Doctor@Example.com ", "securepass", "Dr. Example",
                "+998901234567", "verified-ticket", "Cardiology", "Central Clinic", null,
                "Tashkent", 41.3111, 69.2797, 8, new BigDecimal("125000.00"),
                "Uzbek, Russian", true);
    }
}
