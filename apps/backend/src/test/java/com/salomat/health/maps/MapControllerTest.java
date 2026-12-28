package com.salomat.health.maps;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.setup.MockMvcBuilders.standaloneSetup;

import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.place.PlaceRepository;
import com.salomat.health.user.UserRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.web.servlet.MockMvc;

@ExtendWith(MockitoExtension.class)
class MapControllerTest {
    @Mock private MapProvider provider;
    @Mock private PlaceRepository places;
    @Mock private DoctorRepository doctors;
    @Mock private UserRepository users;
    @InjectMocks private MapController controller;

    @Test
    void summaryReturnsDatabaseCountsByResourceType() throws Exception {
        when(places.countByType("PHARMACY")).thenReturn(41L);
        when(places.countByType("LABORATORY")).thenReturn(12L);
        when(places.countByType("CLINIC")).thenReturn(23L);
        when(places.countByType("HOSPITAL")).thenReturn(8L);
        when(doctors.count()).thenReturn(67L);
        when(users.count()).thenReturn(940L);
        MockMvc mvc = standaloneSetup(controller).build();

        mvc.perform(get("/api/v1/maps/summary"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.pharmacies").value(41))
                .andExpect(jsonPath("$.laboratories").value(12))
                .andExpect(jsonPath("$.clinics").value(23))
                .andExpect(jsonPath("$.hospitals").value(8))
                .andExpect(jsonPath("$.doctors").value(67))
                .andExpect(jsonPath("$.users").value(940));
    }
}
