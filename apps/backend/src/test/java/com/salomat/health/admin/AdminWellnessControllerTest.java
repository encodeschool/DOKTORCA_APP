package com.salomat.health.admin;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.health.MeasurementRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AdminWellnessControllerTest {
    @Mock private MeasurementRepository measurements;

    @Test
    void suppressesWellnessAveragesForSmallGroups() {
        when(measurements.countRecentlyActiveWellnessProfiles()).thenReturn(4L);
        when(measurements.countProfilesWithBodyMeasurements()).thenReturn(4L);
        when(measurements.countProfilesWithStepsToday()).thenReturn(3L);
        when(measurements.countProfilesWithWaterToday()).thenReturn(2L);

        var summary = new AdminWellnessController(measurements).wellnessSummary();

        assertEquals(4, summary.recentlyActiveProfiles());
        assertNull(summary.averageLatestBmi());
        assertNull(summary.averageStepsToday());
        assertNull(summary.averageWaterMlToday());
        verify(measurements, never()).averageLatestBmi();
        verify(measurements, never()).averageStepsToday();
        verify(measurements, never()).averageWaterMlToday();
    }

    @Test
    void returnsAggregatesForGroupsOfAtLeastFiveProfiles() {
        when(measurements.countRecentlyActiveWellnessProfiles()).thenReturn(8L);
        when(measurements.countProfilesWithBodyMeasurements()).thenReturn(7L);
        when(measurements.countProfilesWithStepsToday()).thenReturn(5L);
        when(measurements.countProfilesWithWaterToday()).thenReturn(6L);
        when(measurements.averageLatestBmi()).thenReturn(23.4);
        when(measurements.averageStepsToday()).thenReturn(6150.0);
        when(measurements.averageWaterMlToday()).thenReturn(1430.0);

        var summary = new AdminWellnessController(measurements).wellnessSummary();

        assertEquals(8, summary.recentlyActiveProfiles());
        assertEquals(23.4, summary.averageLatestBmi());
        assertEquals(6150.0, summary.averageStepsToday());
        assertEquals(1430.0, summary.averageWaterMlToday());
    }
}
