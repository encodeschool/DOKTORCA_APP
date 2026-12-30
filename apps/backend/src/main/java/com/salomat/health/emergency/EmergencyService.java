package com.salomat.health.emergency;

import com.salomat.health.audit.AuditService;
import com.salomat.health.appointment.Appointment;
import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.notification.NotificationService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class EmergencyService {
    /** What the Health ID screen and the QR scan show. */
    public record HealthId(String fullName, String bloodGroup, String allergies, String medications,
                           String conditions, String contacts, String qrToken) {}

    public record UpdateRequest(String bloodGroup, String allergies, String medications, String conditions, String contacts) {}

    public record SosRequest(Double latitude, Double longitude) {}
    public enum RecipientSource { ADMIN, NEAREST_DOCTOR, LAST_VISITED_DOCTOR }
    public record SosRecipient(String name, Role role, RecipientSource source) {}
    public record SosResult(List<SosRecipient> recipients) {}

    private static final double NEAREST_DOCTOR_RADIUS_METERS = 50_000;
    private static final int MAX_NEAREST_DOCTORS = 3;
    private static final String GENERIC_SOS_PUSH_BODY =
            "SOS alert. Open the app to view patient contact details and location.";

    private final EmergencyProfileRepository repository;
    private final Users users;
    private final AuditService audit;
    private final NotificationService notifications;
    private final AppointmentRepository appointments;
    private final DoctorRepository doctors;

    public EmergencyService(EmergencyProfileRepository repository, Users users, AuditService audit,
                            NotificationService notifications, AppointmentRepository appointments,
                            DoctorRepository doctors) {
        this.repository = repository;
        this.users = users;
        this.audit = audit;
        this.notifications = notifications;
        this.appointments = appointments;
        this.doctors = doctors;
    }

    @Transactional
    public HealthId mine(String email) {
        User user = users.require(email);
        return toDto(user, profileFor(user));
    }

    @Transactional
    public HealthId update(String email, UpdateRequest req) {
        User user = users.require(email);
        EmergencyProfile p = profileFor(user);
        p.setBloodGroup(req.bloodGroup());
        p.setAllergies(req.allergies());
        p.setMedications(req.medications());
        p.setConditions(req.conditions());
        p.setContacts(req.contacts());
        return toDto(user, p);
    }

    /** Authorised healthcare staff scan the QR token. Every scan is audited. */
    @Transactional
    public HealthId scan(String staffEmail, String token) {
        EmergencyProfile p = repository.findByQrToken(token).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "HEALTH_ID_NOT_FOUND", "Health ID not found"));
        User owner = users.require(p.getUserId());
        audit.record(users.require(staffEmail), "HEALTH_ID_SCAN", owner.getId(), "emergency-profile");
        return toDto(owner, p);
    }

    /** Sends a clearly labelled, non-emergency BLE test notification to responders. */
    @Transactional
    public SosResult sendSosTest(String patientEmail) {
        return notifyResponders(users.require(patientEmail), true, null);
    }

    @Transactional
    public SosResult sendSos(String patientEmail, SosRequest request) {
        User patient = users.require(patientEmail);
        validateLocation(request);
        return notifyResponders(patient, false, request);
    }

    private SosResult notifyResponders(User patient, boolean test, SosRequest location) {
        List<User> admins = users.findAllByRoleIn(List.of(Role.ADMIN, Role.SUPER_ADMIN));
        if (admins.isEmpty()) {
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE, "NO_ADMIN_RECIPIENTS",
                    "No admin account is available to receive SOS notifications");
        }
        Map<UUID, User> recipients = new LinkedHashMap<>();
        Map<UUID, RecipientSource> sources = new LinkedHashMap<>();
        admins.forEach(admin -> {
            recipients.put(admin.getId(), admin);
            sources.put(admin.getId(), RecipientSource.ADMIN);
        });

        doctorsFor(patient, test ? null : location).forEach(selection -> {
            User doctor = selection.doctor();
            recipients.putIfAbsent(doctor.getId(), doctor);
            sources.putIfAbsent(doctor.getId(), selection.source());
        });

        String type = test ? "SOS_TEST" : "SOS";
        String title = test ? "SOS TEST — not an emergency" : "SOS ALERT";
        String body = test
                ? "A patient sent a BLE SOS test. This is a test; no emergency response is requested."
                : sosDetails(patient, location);
        recipients.values().forEach(recipient ->
                notifications.send(
                        recipient.getId(),
                        type,
                        title,
                        body,
                        test ? body : GENERIC_SOS_PUSH_BODY));
        List<SosRecipient> deliveredTo = recipients.values().stream()
                .map(recipient -> new SosRecipient(
                        recipient.getFullName(), recipient.getRole(), sources.get(recipient.getId())))
                .toList();
        return new SosResult(deliveredTo);
    }

    private List<DoctorSelection> doctorsFor(User patient, SosRequest location) {
        Map<UUID, DoctorSelection> selected = new LinkedHashMap<>();
        if (location != null) {
            doctors.findNearestDoctorsWithAccounts(
                            location.latitude(), location.longitude(),
                            NEAREST_DOCTOR_RADIUS_METERS, MAX_NEAREST_DOCTORS)
                    .forEach(doctor -> addDoctor(selected, doctor, RecipientSource.NEAREST_DOCTOR));
        }
        appointments
                .findFirstSelfVisitByPatientIdAndStatus(
                        patient.getId(), FamilyMember.Relation.SELF, AppointmentStatus.COMPLETED)
                .map(Appointment::getDoctor)
                .ifPresent(doctor -> addDoctor(
                        selected, doctor, RecipientSource.LAST_VISITED_DOCTOR));
        return List.copyOf(selected.values());
    }

    private void addDoctor(
            Map<UUID, DoctorSelection> selected, Doctor doctor, RecipientSource source) {
        if (doctor.getUserId() == null) return;
        User account = users.require(doctor.getUserId());
        if (account.getRole() == Role.DOCTOR) {
            selected.putIfAbsent(account.getId(), new DoctorSelection(account, source));
        }
    }

    private String sosDetails(User patient, SosRequest location) {
        EmergencyProfile profile = repository.findById(patient.getId()).orElse(null);
        return String.join("\n",
                "Patient: " + valueOrNotProvided(patient.getFullName()),
                "Username / login: " + valueOrNotProvided(patient.getEmail()),
                "Phone: " + valueOrNotProvided(patient.getPhoneNumber()),
                "Emergency contacts: " + valueOrNotProvided(profile == null ? null : profile.getContacts()),
                "Blood group: " + valueOrNotProvided(profile == null ? null : profile.getBloodGroup()),
                "Allergies: " + valueOrNotProvided(profile == null ? null : profile.getAllergies()),
                "Medications: " + valueOrNotProvided(profile == null ? null : profile.getMedications()),
                "Conditions: " + valueOrNotProvided(profile == null ? null : profile.getConditions()),
                location == null ? "Location: unavailable" : locationDetails(location));
    }

    private static String locationDetails(SosRequest location) {
        String coordinates = location.latitude() + "," + location.longitude();
        return "Location: https://maps.google.com/?q=" + coordinates + " (" + coordinates + ")";
    }

    private static String valueOrNotProvided(String value) {
        return value == null || value.isBlank() ? "Not provided" : value.trim();
    }

    private static void validateLocation(SosRequest location) {
        if (location == null) return;
        Double latitude = location.latitude();
        Double longitude = location.longitude();
        if (latitude == null || longitude == null
                || !Double.isFinite(latitude) || !Double.isFinite(longitude)
                || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
            throw new BusinessException(
                    HttpStatus.BAD_REQUEST, "INVALID_SOS_LOCATION", "SOS location coordinates are invalid");
        }
    }

    private record DoctorSelection(User doctor, RecipientSource source) {}

    private EmergencyProfile profileFor(User user) {
        return repository.findById(user.getId()).orElseGet(() -> {
            EmergencyProfile p = new EmergencyProfile();
            p.setUserId(user.getId());
            p.setQrToken(UUID.randomUUID().toString().replace("-", ""));
            return repository.save(p);
        });
    }

    private HealthId toDto(User u, EmergencyProfile p) {
        return new HealthId(u.getFullName(), p.getBloodGroup(), p.getAllergies(), p.getMedications(),
                p.getConditions(), p.getContacts(), p.getQrToken());
    }
}
