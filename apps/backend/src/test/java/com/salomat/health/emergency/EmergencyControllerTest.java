package com.salomat.health.emergency;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.setup.MockMvcBuilders.standaloneSetup;

import com.salomat.health.user.Role;
import java.security.Principal;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

@ExtendWith(MockitoExtension.class)
class EmergencyControllerTest {
    @Mock private EmergencyService service;
    @InjectMocks private EmergencyController controller;

    @Test
    void sosTestRouteIsRegisteredAndReturnsAdminRecipientCount() throws Exception {
        Principal patient = () -> "patient@example.test";
        when(service.sendSosTest("patient@example.test"))
                .thenReturn(new EmergencyService.SosResult(List.of(
                        new EmergencyService.SosRecipient(
                                "Platform Admin", Role.ADMIN, EmergencyService.RecipientSource.ADMIN),
                        new EmergencyService.SosRecipient(
                                "Dr. Visited", Role.DOCTOR,
                                EmergencyService.RecipientSource.LAST_VISITED_DOCTOR))));
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(post("/api/v1/health-id/sos-test")
                        .principal(patient)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.recipients[0].name").value("Platform Admin"))
                .andExpect(jsonPath("$.recipients[1].role").value("DOCTOR"))
                .andExpect(jsonPath("$.recipients[1].source").value("LAST_VISITED_DOCTOR"));

        verify(service).sendSosTest("patient@example.test");
    }

    @Test
    void physicalSosRouteForwardsTheAuthenticatedPatient() throws Exception {
        Principal patient = () -> "patient@example.test";
        when(service.sendSos("patient@example.test", null))
                .thenReturn(new EmergencyService.SosResult(List.of(
                        new EmergencyService.SosRecipient(
                                "Platform Admin", Role.ADMIN, EmergencyService.RecipientSource.ADMIN))));
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(post("/api/v1/health-id/sos")
                        .principal(patient)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.recipients[0].name").value("Platform Admin"));

        verify(service).sendSos("patient@example.test", null);
    }

    @Test
    void physicalSosRouteAcceptsCurrentCoordinates() throws Exception {
        Principal patient = () -> "patient@example.test";
        var request = new EmergencyService.SosRequest(41.31, 69.24);
        when(service.sendSos("patient@example.test", request))
                .thenReturn(new EmergencyService.SosResult(List.of(
                        new EmergencyService.SosRecipient(
                                "Dr. Nearby", Role.DOCTOR,
                                EmergencyService.RecipientSource.NEAREST_DOCTOR))));
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(post("/api/v1/health-id/sos")
                        .principal(patient)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"latitude\":41.31,\"longitude\":69.24}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.recipients[0].source").value("NEAREST_DOCTOR"));

        verify(service).sendSos("patient@example.test", request);
    }
}
