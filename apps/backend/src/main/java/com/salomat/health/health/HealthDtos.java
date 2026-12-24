package com.salomat.health.health;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

public final class HealthDtos {
    private HealthDtos() {}

    public record MeasurementRequest(@NotNull MeasurementType type, @PositiveOrZero double value, Double value2, Instant measuredAt,
                                     String source) {}

    public record DailyStepsRequest(@NotNull @PositiveOrZero Integer steps) {}

    public record Point(Instant at, double value, Double value2, String source) {}

    /** Series per type for charts, plus BMI computed from the latest height and weight. */
    public record GrowthResponse(Map<MeasurementType, List<Point>> series, Double latestBmi) {}

    public record VaccinationRequest(@NotNull String vaccine, @NotNull LocalDate givenOn, String clinic,
                                     String doctor, LocalDate nextDoseOn) {}
}
