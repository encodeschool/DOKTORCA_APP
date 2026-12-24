package com.salomat.health.health;

import com.salomat.health.common.BusinessException;
import com.salomat.health.family.FamilyService;
import com.salomat.health.health.HealthDtos.*;
import com.salomat.health.timeline.TimelineService;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class HealthService {
    private static final List<MeasurementType> GROWTH_TYPES =
            List.of(MeasurementType.HEIGHT, MeasurementType.WEIGHT, MeasurementType.HEAD_CIRCUMFERENCE);

    private final MeasurementRepository measurements;
    private final VaccinationRepository vaccinations;
    private final FamilyService family;
    private final TimelineService timeline;

    public HealthService(MeasurementRepository measurements, VaccinationRepository vaccinations,
                         FamilyService family, TimelineService timeline) {
        this.measurements = measurements;
        this.vaccinations = vaccinations;
        this.family = family;
        this.timeline = timeline;
    }

    @Transactional
    public Measurement addMeasurement(String email, UUID memberId, MeasurementRequest req) {
        family.requireOwned(email, memberId);
        if (req.type() != MeasurementType.STEP_COUNT && req.value() <= 0) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                    "Measurement value must be positive");
        }
        if (req.type() == MeasurementType.BLOOD_PRESSURE && req.value2() == null) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Blood pressure needs both values");
        }
        var m = new Measurement();
        m.setMemberId(memberId);
        m.setType(req.type());
        m.setValue(req.value());
        m.setValue2(req.value2());
        m.setMeasuredAt(req.measuredAt() == null ? Instant.now() : req.measuredAt());
        if ("WOKWI_SIMULATION".equals(req.source())) {
            m.setSource(req.source());
        }
        return measurements.save(m);
    }

    @Transactional
    public Measurement recordTodaySteps(String email, UUID memberId, int steps, Instant measuredAt) {
        family.requireOwned(email, memberId);
        var startOfDay = LocalDate.ofInstant(measuredAt, ZoneOffset.UTC)
                .atStartOfDay(ZoneOffset.UTC)
                .toInstant();
        var endOfDay = startOfDay.plusSeconds(24 * 60 * 60);
        var measurement = measurements
                .findFirstByMemberIdAndTypeAndSourceAndMeasuredAtGreaterThanEqualAndMeasuredAtLessThanOrderByMeasuredAtDesc(
                        memberId, MeasurementType.STEP_COUNT, "DEVICE_PEDOMETER", startOfDay, endOfDay)
                .orElseGet(Measurement::new);
        measurement.setMemberId(memberId);
        measurement.setType(MeasurementType.STEP_COUNT);
        measurement.setValue(steps);
        measurement.setMeasuredAt(measuredAt);
        measurement.setSource("DEVICE_PEDOMETER");
        return measurements.save(measurement);
    }

    @Transactional(readOnly = true)
    public List<Point> series(String email, UUID memberId, MeasurementType type, Instant since) {
        family.requireOwned(email, memberId);
        var series = since == null
                ? measurements.findByMemberIdAndTypeOrderByMeasuredAt(memberId, type)
                : measurements.findByMemberIdAndTypeAndMeasuredAtGreaterThanEqualOrderByMeasuredAt(
                        memberId, type, since);
        return toPoints(series);
    }

    @Transactional(readOnly = true)
    public GrowthResponse growth(String email, UUID memberId) {
        family.requireOwned(email, memberId);
        Map<MeasurementType, List<Point>> series = new EnumMap<>(MeasurementType.class);
        for (MeasurementType type : GROWTH_TYPES) {
            series.put(type, toPoints(measurements.findByMemberIdAndTypeOrderByMeasuredAt(memberId, type)));
        }
        return new GrowthResponse(series, latestBmi(series));
    }

    @Transactional
    public Vaccination addVaccination(String email, UUID memberId, VaccinationRequest req) {
        var member = family.requireOwned(email, memberId);
        var v = new Vaccination();
        v.setMemberId(memberId);
        v.setVaccine(req.vaccine());
        v.setGivenOn(req.givenOn());
        v.setClinic(req.clinic());
        v.setDoctor(req.doctor());
        v.setNextDoseOn(req.nextDoseOn());
        vaccinations.save(v);
        timeline.record(member.getOwnerId(), memberId, "VACCINATION", "Vaccination: " + req.vaccine(),
                req.clinic(), req.givenOn().atStartOfDay().toInstant(ZoneOffset.UTC));
        return v;
    }

    @Transactional(readOnly = true)
    public List<Vaccination> vaccinations(String email, UUID memberId) {
        family.requireOwned(email, memberId);
        return vaccinations.findByMemberIdOrderByGivenOnDesc(memberId);
    }

    private List<Point> toPoints(List<Measurement> list) {
        return list.stream()
                .map(m -> new Point(m.getMeasuredAt(), m.getValue(), m.getValue2(), m.getSource()))
                .toList();
    }

    /** BMI = kg / m^2, using the most recent height (cm) and weight (kg). */
    private Double latestBmi(Map<MeasurementType, List<Point>> series) {
        var heights = series.get(MeasurementType.HEIGHT);
        var weights = series.get(MeasurementType.WEIGHT);
        if (heights.isEmpty() || weights.isEmpty()) return null;
        double m = heights.get(heights.size() - 1).value() / 100.0;
        double kg = weights.get(weights.size() - 1).value();
        return Math.round(kg / (m * m) * 10.0) / 10.0;
    }
}
