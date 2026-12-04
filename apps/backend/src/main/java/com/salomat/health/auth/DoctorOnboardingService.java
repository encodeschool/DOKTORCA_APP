package com.salomat.health.auth;

import com.salomat.health.admin.AdminDtos.DoctorApplicationSummary;
import com.salomat.health.admin.AdminDtos.DoctorRequest;
import com.salomat.health.admin.AdminDtos.DoctorSummary;
import com.salomat.health.auth.AuthDtos.AcceptDoctorInvitationRequest;
import com.salomat.health.auth.AuthDtos.DoctorRegistrationReceipt;
import com.salomat.health.auth.AuthDtos.DoctorRegistrationRequest;
import com.salomat.health.auth.AuthDtos.TokenResponse;
import com.salomat.health.auth.AuthDtos.VerificationPurpose;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorApplication;
import com.salomat.health.doctor.DoctorApplicationRepository;
import com.salomat.health.doctor.DoctorInvitation;
import com.salomat.health.doctor.DoctorInvitationRepository;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DoctorOnboardingService {
    private static final Duration INVITATION_TTL = Duration.ofHours(48);
    private static final SecureRandom RANDOM = new SecureRandom();

    private final UserRepository users;
    private final DoctorRepository doctors;
    private final DoctorApplicationRepository applications;
    private final DoctorInvitationRepository invitations;
    private final PasswordEncoder passwordEncoder;
    private final DoctorInvitationMailer mailer;
    private final NotificationService notifications;
    private final JwtService jwt;
    private final SmsVerificationService smsVerification;
    private final String adminBaseUrl;

    public DoctorOnboardingService(UserRepository users, DoctorRepository doctors,
                                   DoctorApplicationRepository applications,
                                   DoctorInvitationRepository invitations,
                                   PasswordEncoder passwordEncoder, DoctorInvitationMailer mailer,
                                   NotificationService notifications, JwtService jwt,
                                   SmsVerificationService smsVerification,
                                   @Value("${app.admin.base-url:http://localhost:5174}") String adminBaseUrl) {
        this.users = users;
        this.doctors = doctors;
        this.applications = applications;
        this.invitations = invitations;
        this.passwordEncoder = passwordEncoder;
        this.mailer = mailer;
        this.notifications = notifications;
        this.jwt = jwt;
        this.smsVerification = smsVerification;
        this.adminBaseUrl = adminBaseUrl.replaceAll("/+$", "");
    }

    @Transactional
    public DoctorRegistrationReceipt registerDoctor(DoctorRegistrationRequest request) {
        String email = normalizeEmail(request.email());
        ensureEmailAvailable(email);
        smsVerification.consume(request.verificationToken(), email, request.phoneNumber(),
                VerificationPurpose.DOCTOR);

        User user = new User();
        user.setEmail(email);
        user.setFullName(request.fullName().trim());
        user.setPhoneNumber(request.phoneNumber().trim());
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(Role.DOCTOR_PENDING);
        users.save(user);

        DoctorApplication application = new DoctorApplication();
        application.setUserId(user.getId());
        application.setSpecialization(request.specialization().trim());
        application.setClinicName(request.clinicName().trim());
        application.setAddress(trimToNull(request.address()));
        application.setCity(trimToNull(request.city()));
        application.setLatitude(request.latitude());
        application.setLongitude(request.longitude());
        application.setExperienceYears(request.experienceYears());
        application.setConsultationPrice(request.consultationPrice());
        application.setLanguages(trimToNull(request.languages()));
        application.setOnlineAvailable(request.onlineAvailable());
        applications.save(application);

        String notificationBody = user.getFullName() + " · " + application.getSpecialization();
        users.findAllByRoleIn(List.of(Role.ADMIN, Role.SUPER_ADMIN)).forEach(admin ->
                notifications.send(admin.getId(), "DOCTOR_APPLICATION",
                        "New doctor application", notificationBody));

        return new DoctorRegistrationReceipt("PENDING",
                "Your application was submitted and is waiting for admin approval.");
    }

    @Transactional(readOnly = true)
    public List<DoctorApplicationSummary> pendingApplications() {
        return applications.findAllByStatusOrderBySubmittedAtAsc(DoctorApplication.Status.PENDING).stream()
                .map(application -> {
                    User user = users.findById(application.getUserId()).orElseThrow(() ->
                            new BusinessException(HttpStatus.NOT_FOUND, "DOCTOR_ACCOUNT_NOT_FOUND",
                                    "Doctor applicant account not found"));
                    return applicationSummary(application, user);
                })
                .toList();
    }

    @Transactional
    public DoctorSummary approveApplication(Long applicationId) {
        DoctorApplication application = applications
                .findByIdAndStatusForUpdate(applicationId, DoctorApplication.Status.PENDING)
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "APPLICATION_NOT_FOUND",
                        "Pending doctor application not found"));
        User user = users.findById(application.getUserId()).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "DOCTOR_ACCOUNT_NOT_FOUND",
                        "Doctor applicant account not found"));
        if (user.getRole() != Role.DOCTOR_PENDING) {
            throw new BusinessException(HttpStatus.CONFLICT, "APPLICATION_STATE_CONFLICT",
                    "This doctor application is no longer pending");
        }

        Doctor doctor = doctorFrom(application, user.getFullName());
        doctor.setUserId(user.getId());
        Doctor savedDoctor = doctors.save(doctor);
        user.setRole(Role.DOCTOR);
        users.save(user);
        application.setStatus(DoctorApplication.Status.APPROVED);
        application.setReviewedAt(Instant.now());
        applications.save(application);
        return doctorSummary(savedDoctor);
    }

    @Transactional
    public DoctorSummary createDirectoryDoctor(DoctorRequest request) {
        String email = request.email() == null || request.email().isBlank()
                ? null : normalizeEmail(request.email());
        if (email != null) {
            ensureEmailAvailable(email);
            mailer.ensureConfigured();
        }

        Doctor doctor = new Doctor();
        doctor.setFullName(request.fullName().trim());
        doctor.setSpecialization(request.specialization().trim());
        doctor.setClinicName(request.clinicName().trim());
        doctor.setAddress(trimToNull(request.address()));
        doctor.setCity(trimToNull(request.city()));
        doctor.setLatitude(request.latitude());
        doctor.setLongitude(request.longitude());
        doctor.setExperienceYears(request.experienceYears());
        doctor.setConsultationPrice(request.consultationPrice());
        doctor.setLanguages(trimToNull(request.languages()));
        doctor.setOnlineAvailable(request.onlineAvailable());
        doctor.setRating(BigDecimal.ZERO);
        doctor.setReviewsCount(0);

        if (email == null) {
            return doctorSummary(doctors.save(doctor));
        }

        User user = new User();
        user.setEmail(email);
        user.setFullName(request.fullName().trim());
        user.setPasswordHash(passwordEncoder.encode(randomSecret()));
        user.setRole(Role.DOCTOR_PENDING);
        users.save(user);
        doctor.setUserId(user.getId());
        Doctor savedDoctor = doctors.save(doctor);
        createAndSendInvitation(user, request.fullName().trim());
        return doctorSummary(savedDoctor);
    }

    @Transactional
    public TokenResponse acceptInvitation(AcceptDoctorInvitationRequest request) {
        DoctorInvitation invitation = invitations.findByTokenHashForUpdate(hashToken(request.token()))
                .orElseThrow(() -> new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_INVITATION",
                        "This doctor invitation is invalid"));
        if (invitation.getUsedAt() != null || !invitation.getExpiresAt().isAfter(Instant.now())) {
            throw new BusinessException(HttpStatus.GONE, "INVITATION_EXPIRED",
                    "This doctor invitation has expired or has already been used");
        }

        User user = users.findById(invitation.getUserId()).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "DOCTOR_ACCOUNT_NOT_FOUND",
                        "Doctor account not found"));
        if (user.getRole() != Role.DOCTOR_PENDING || doctors.findByUserId(user.getId()).isEmpty()) {
            throw new BusinessException(HttpStatus.CONFLICT, "INVITATION_STATE_CONFLICT",
                    "This doctor invitation can no longer be used");
        }

        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(Role.DOCTOR);
        invitation.setUsedAt(Instant.now());
        users.save(user);
        invitations.save(invitation);
        String role = user.getRole().name();
        return new TokenResponse(jwt.accessToken(user.getEmail(), role),
                jwt.refreshToken(user.getEmail(), role), role);
    }

    private void createAndSendInvitation(User user, String doctorName) {
        String token = newToken();
        DoctorInvitation invitation = new DoctorInvitation();
        invitation.setUserId(user.getId());
        invitation.setTokenHash(hashToken(token));
        invitation.setExpiresAt(Instant.now().plus(INVITATION_TTL));
        invitations.save(invitation);
        String setupUrl = adminBaseUrl + "/doctor-invitation?token=" + token;
        mailer.sendSetupLink(user.getEmail(), doctorName, setupUrl);
    }

    private void ensureEmailAvailable(String email) {
        if (users.existsByEmailIgnoreCase(email)) {
            throw new BusinessException(HttpStatus.CONFLICT, "EMAIL_TAKEN", "Email is already registered");
        }
    }

    private DoctorApplicationSummary applicationSummary(DoctorApplication application, User user) {
        return new DoctorApplicationSummary(application.getId(), user.getFullName(), user.getEmail(),
                application.getSpecialization(), application.getClinicName(), application.getAddress(),
                application.getCity(), application.getLatitude(), application.getLongitude(),
                application.getExperienceYears(), application.getConsultationPrice(),
                application.getLanguages(), application.isOnlineAvailable(), application.getSubmittedAt());
    }

    private Doctor doctorFrom(DoctorApplication application, String fullName) {
        Doctor doctor = new Doctor();
        doctor.setFullName(fullName);
        doctor.setSpecialization(application.getSpecialization());
        doctor.setClinicName(application.getClinicName());
        doctor.setAddress(application.getAddress());
        doctor.setCity(application.getCity());
        doctor.setLatitude(application.getLatitude());
        doctor.setLongitude(application.getLongitude());
        doctor.setExperienceYears(application.getExperienceYears());
        doctor.setConsultationPrice(application.getConsultationPrice());
        doctor.setLanguages(application.getLanguages());
        doctor.setOnlineAvailable(application.isOnlineAvailable());
        doctor.setRating(BigDecimal.ZERO);
        doctor.setReviewsCount(0);
        return doctor;
    }

    private DoctorSummary doctorSummary(Doctor doctor) {
        return new DoctorSummary(doctor.getId(), doctor.getFullName(), doctor.getSpecialization(),
                doctor.getClinicName(), doctor.getAddress(), doctor.getCity(), doctor.getLatitude(),
                doctor.getLongitude(), doctor.getRating(), doctor.getReviewsCount(),
                doctor.getExperienceYears(), doctor.getConsultationPrice(), doctor.getLanguages(),
                doctor.isOnlineAvailable());
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private String randomSecret() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private String newToken() {
        return randomSecret();
    }

    private String hashToken(String token) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 is required by the Java runtime", e);
        }
    }
}
