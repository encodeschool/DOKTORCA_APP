package com.salomat.health.admin;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.auth.DoctorOnboardingService;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorApplicationRepository;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.place.Place;
import com.salomat.health.place.PlaceRepository;
import com.salomat.health.user.UserRepository;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import com.salomat.health.admin.AdminDtos.DoctorSummary;

class AdminControllerTest {
    @Test
    void delegatesDoctorCreationToOnboardingService() {
        DoctorRepository doctors = mock(DoctorRepository.class);
        DoctorOnboardingService onboarding = mock(DoctorOnboardingService.class);
        AdminDtos.DoctorRequest request = new AdminDtos.DoctorRequest(
                "Dr. Example", "Cardiology", "Central Clinic", "Main street", "Tashkent",
                41.3111, 69.2797, 8, new BigDecimal("125000.00"), "Uzbek, Russian", true, null);
        DoctorSummary summary = new DoctorSummary(17L, "Dr. Example", "Cardiology", "Central Clinic",
                "Main street", "Tashkent", 41.3111, 69.2797, BigDecimal.ZERO, 0, 8,
                new BigDecimal("125000.00"), "Uzbek, Russian", true);
        when(onboarding.createDirectoryDoctor(request)).thenReturn(summary);
        AdminController controller = controller(doctors, mock(PlaceRepository.class), onboarding);

        assertEquals(17L, controller.addDoctor(request).id());
        verify(onboarding).createDirectoryDoctor(request);
    }

    @Test
    void createsFacilityWithSelectedTypeAndLocation() {
        PlaceRepository places = mock(PlaceRepository.class);
        when(places.save(any(Place.class))).thenAnswer(invocation -> {
            Place place = invocation.getArgument(0);
            place.setId(23L);
            return place;
        });
        AdminController controller = controller(mock(DoctorRepository.class), places, mock(DoctorOnboardingService.class));

        var result = controller.addPlace(new AdminDtos.PlaceRequest(
                AdminDtos.PlaceType.PHARMACY, "Community Pharmacy", "Main street", "Tashkent",
                "+998 71 000 00 00", "08:00-22:00", 41.31, 69.28));

        assertEquals(23L, result.id());
        assertEquals("PHARMACY", result.type());
        assertEquals(41.31, result.latitude());
    }

    private AdminController controller(DoctorRepository doctors, PlaceRepository places,
                                       DoctorOnboardingService onboarding) {
        return new AdminController(mock(UserRepository.class), doctors,
                mock(AppointmentRepository.class), places, mock(DoctorApplicationRepository.class), onboarding);
    }
}
