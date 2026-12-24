package com.salomat.health.admin;

import com.salomat.health.health.MeasurementRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin")
@PreAuthorize("hasAnyRole('ADMIN','SUPER_ADMIN')")
public class AdminWellnessController {
    private final MeasurementRepository measurements;

    public AdminWellnessController(MeasurementRepository measurements) {
        this.measurements = measurements;
    }

    @GetMapping("/wellness-summary")
    public WellnessSummary wellnessSummary() {
        Double bmi = measurements.countProfilesWithBodyMeasurements() >= 5
                ? measurements.averageLatestBmi()
                : null;
        Double steps = measurements.countProfilesWithStepsToday() >= 5
                ? measurements.averageStepsToday()
                : null;
        Double water = measurements.countProfilesWithWaterToday() >= 5
                ? measurements.averageWaterMlToday()
                : null;
        return new WellnessSummary(
                measurements.countRecentlyActiveWellnessProfiles(),
                bmi,
                steps,
                water);
    }

    public record WellnessSummary(
            long recentlyActiveProfiles,
            Double averageLatestBmi,
            Double averageStepsToday,
            Double averageWaterMlToday) {}
}
