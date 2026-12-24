package com.salomat.health.health;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.family.FamilyService;
import com.salomat.health.health.HealthDtos.MeasurementRequest;
import com.salomat.health.timeline.TimelineService;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class HealthServiceTest {
    @Mock private MeasurementRepository measurements;
    @Mock private VaccinationRepository vaccinations;
    @Mock private FamilyService family;
    @Mock private TimelineService timeline;

    private HealthService service;

    @BeforeEach
    void setUp() {
        service = new HealthService(measurements, vaccinations, family, timeline);
    }

    @Test
    void recordsWaterAsAnOwnedHealthMeasurement() {
        var memberId = UUID.randomUUID();
        var at = Instant.parse("2026-12-24T12:00:00Z");
        when(measurements.save(any(Measurement.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        var saved = service.addMeasurement(
                "patient@example.com",
                memberId,
                new MeasurementRequest(MeasurementType.WATER_ML, 250, null, at, null));

        assertEquals(memberId, saved.getMemberId());
        assertEquals(MeasurementType.WATER_ML, saved.getType());
        assertEquals(250, saved.getValue());
        verify(family).requireOwned("patient@example.com", memberId);
    }

    @Test
    void updatesTheExistingDeviceStepSnapshotForToday() {
        var memberId = UUID.randomUUID();
        var at = Instant.parse("2026-12-24T12:00:00Z");
        var existing = new Measurement();
        when(measurements
                .findFirstByMemberIdAndTypeAndSourceAndMeasuredAtGreaterThanEqualAndMeasuredAtLessThanOrderByMeasuredAtDesc(
                        any(), any(), any(), any(), any()))
                .thenReturn(Optional.of(existing));
        when(measurements.save(existing)).thenReturn(existing);

        var saved = service.recordTodaySteps("patient@example.com", memberId, 3210, at);

        assertSame(existing, saved);
        assertEquals(memberId, saved.getMemberId());
        assertEquals(MeasurementType.STEP_COUNT, saved.getType());
        assertEquals(3210, saved.getValue());
        assertEquals("DEVICE_PEDOMETER", saved.getSource());
        verify(family).requireOwned("patient@example.com", memberId);
    }
}
