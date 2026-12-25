package com.salomat.health.health;

import com.salomat.health.health.HealthDtos.*;
import java.time.Instant;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/family/{memberId}")
public class HealthController {
    private final HealthService service;

    public HealthController(HealthService service) { this.service = service; }

    @PostMapping("/measurements")
    @ResponseStatus(HttpStatus.CREATED)
    public Measurement add(Principal me, @PathVariable UUID memberId, @Valid @RequestBody MeasurementRequest req) {
        return service.addMeasurement(me.getName(), memberId, req);
    }

    @GetMapping("/measurements")
    public List<Point> series(
            Principal me,
            @PathVariable UUID memberId,
            @RequestParam MeasurementType type,
            @RequestParam(required = false)
                    @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) Instant since) {
        return service.series(me.getName(), memberId, type, since);
    }

    @PutMapping("/steps/today")
    public Measurement recordTodaySteps(Principal me, @PathVariable UUID memberId,
                                        @Valid @RequestBody DailyStepsRequest req) {
        return service.recordTodaySteps(me.getName(), memberId, req.steps(), Instant.now());
    }

    @GetMapping("/growth")
    public GrowthResponse growth(Principal me, @PathVariable UUID memberId) {
        return service.growth(me.getName(), memberId);
    }

    @PostMapping("/vaccinations")
    @ResponseStatus(HttpStatus.CREATED)
    public Vaccination addVaccination(Principal me, @PathVariable UUID memberId, @Valid @RequestBody VaccinationRequest req) {
        return service.addVaccination(me.getName(), memberId, req);
    }

    @GetMapping("/vaccinations")
    public List<Vaccination> vaccinations(Principal me, @PathVariable UUID memberId) {
        return service.vaccinations(me.getName(), memberId);
    }
}
