package com.salomat.health.health;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.setup.MockMvcBuilders.standaloneSetup;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.MediaType;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.web.servlet.MockMvc;

@ExtendWith(MockitoExtension.class)
class HealthControllerTest {
    @Mock private HealthService service;
    @InjectMocks private HealthController controller;

    @Test
    void parsesIsoInstantSinceForMeasurements() throws Exception {
        var memberId = UUID.randomUUID();
        var since = Instant.parse("2026-12-24T19:00:00.000Z");
        when(service.series("patient@example.com", memberId, MeasurementType.WATER_ML, since))
                .thenReturn(List.of());
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(get("/api/v1/family/{memberId}/measurements", memberId)
                        .principal(() -> "patient@example.com")
                        .param("type", "WATER_ML")
                        .param("since", "2026-12-24T19:00:00.000Z"))
                .andExpect(status().isOk())
                .andExpect(content().json("[]"));

        verify(service).series("patient@example.com", memberId, MeasurementType.WATER_ML, since);
    }

    @Test
    void acceptsWaterMeasurementPayload() throws Exception {
        var memberId = UUID.randomUUID();
        when(service.addMeasurement(
                        eq("patient@example.com"),
                        eq(memberId),
                        any()))
                .thenReturn(new Measurement());
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(post("/api/v1/family/{memberId}/measurements", memberId)
                        .principal(() -> "patient@example.com")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"WATER_ML\",\"value\":250}"))
                .andExpect(status().isCreated());

        verify(service).addMeasurement(
                "patient@example.com",
                memberId,
                new HealthDtos.MeasurementRequest(
                        MeasurementType.WATER_ML, 250, null, null, null));
    }
}
