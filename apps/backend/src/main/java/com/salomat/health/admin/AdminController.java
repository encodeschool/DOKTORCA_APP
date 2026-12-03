package com.salomat.health.admin;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.auth.DoctorOnboardingService;
import com.salomat.health.doctor.DoctorApplication;
import com.salomat.health.doctor.DoctorApplicationRepository;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.place.Place;
import com.salomat.health.place.PlaceRepository;
import com.salomat.health.user.Role;
import com.salomat.health.user.UserRepository;
import jakarta.validation.Valid;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import com.salomat.health.admin.AdminDtos.DoctorRequest;
import com.salomat.health.admin.AdminDtos.DoctorSummary;
import com.salomat.health.admin.AdminDtos.DoctorApplicationSummary;
import com.salomat.health.admin.AdminDtos.PlaceRequest;
import com.salomat.health.admin.AdminDtos.PlaceSummary;

@RestController
@RequestMapping("/api/v1/admin")
@PreAuthorize("hasAnyRole('ADMIN','SUPER_ADMIN')")
public class AdminController {
    private final UserRepository users;
    private final DoctorRepository doctors;
    private final AppointmentRepository appointments;
    private final PlaceRepository places;
    private final DoctorApplicationRepository applications;
    private final DoctorOnboardingService doctorOnboarding;

    public AdminController(UserRepository users, DoctorRepository doctors, AppointmentRepository appointments,
                           PlaceRepository places, DoctorApplicationRepository applications,
                           DoctorOnboardingService doctorOnboarding) {
        this.users = users;
        this.doctors = doctors;
        this.appointments = appointments;
        this.places = places;
        this.applications = applications;
        this.doctorOnboarding = doctorOnboarding;
    }

    /** Numbers for the admin dashboard. */
    @GetMapping("/stats")
    public Map<String, Long> stats() {
        Map<String, Long> s = new LinkedHashMap<>();
        s.put("users", users.count());
        s.put("patients", users.countByRole(Role.PATIENT));
        s.put("doctors", doctors.count());
        s.put("pendingDoctorApplications", applications.countByStatus(DoctorApplication.Status.PENDING));
        s.put("appointments", appointments.count());
        s.put("clinics", places.countByType("CLINIC"));
        s.put("hospitals", places.countByType("HOSPITAL"));
        s.put("laboratories", places.countByType("LABORATORY"));
        s.put("pharmacies", places.countByType("PHARMACY"));
        return s;
    }

    @GetMapping("/doctors")
    public List<DoctorSummary> doctors() {
        return doctors.findAll(Sort.by(Sort.Direction.DESC, "id")).stream()
                .map(this::doctorSummary)
                .toList();
    }

    @PostMapping("/doctors")
    @ResponseStatus(HttpStatus.CREATED)
    public DoctorSummary addDoctor(@Valid @RequestBody DoctorRequest request) {
        return doctorOnboarding.createDirectoryDoctor(request);
    }

    @GetMapping("/doctor-applications")
    public List<DoctorApplicationSummary> pendingDoctorApplications() {
        return doctorOnboarding.pendingApplications();
    }

    @PostMapping("/doctor-applications/{id}/approve")
    public DoctorSummary approveDoctorApplication(@PathVariable Long id) {
        return doctorOnboarding.approveApplication(id);
    }

    @GetMapping("/places")
    public List<PlaceSummary> places() {
        return places.findAll(Sort.by(Sort.Direction.DESC, "id")).stream()
                .map(this::placeSummary)
                .toList();
    }

    @PostMapping("/places")
    @ResponseStatus(HttpStatus.CREATED)
    public PlaceSummary addPlace(@Valid @RequestBody PlaceRequest request) {
        Place place = new Place();
        place.setType(request.type().name());
        place.setName(request.name().trim());
        place.setAddress(trimToNull(request.address()));
        place.setCity(trimToNull(request.city()));
        place.setPhone(trimToNull(request.phone()));
        place.setOpeningHours(trimToNull(request.openingHours()));
        place.setLatitude(request.latitude());
        place.setLongitude(request.longitude());
        return placeSummary(places.save(place));
    }

    private DoctorSummary doctorSummary(Doctor doctor) {
        return new DoctorSummary(doctor.getId(), doctor.getFullName(), doctor.getSpecialization(),
                doctor.getClinicName(), doctor.getAddress(), doctor.getCity(), doctor.getLatitude(),
                doctor.getLongitude(), doctor.getRating(), doctor.getReviewsCount(),
                doctor.getExperienceYears(), doctor.getConsultationPrice(), doctor.getLanguages(),
                doctor.isOnlineAvailable());
    }

    private PlaceSummary placeSummary(Place place) {
        return new PlaceSummary(
                place.getId(), place.getType(), place.getName(), place.getAddress(), place.getCity(),
                place.getPhone(), place.getOpeningHours(), place.getLatitude(), place.getLongitude());
    }

    private String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
