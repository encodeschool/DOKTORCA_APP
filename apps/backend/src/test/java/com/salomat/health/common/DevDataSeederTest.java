package com.salomat.health.common;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyService;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

class DevDataSeederTest {
    @Test
    void existingDemoAccountsReceiveConfiguredSeedPassword() throws Exception {
        UserRepository users = mock(UserRepository.class);
        DoctorRepository doctors = mock(DoctorRepository.class);
        FamilyService family = mock(FamilyService.class);
        PasswordEncoder encoder = mock(PasswordEncoder.class);
        User admin = new User();
        User patient = new User();
        when(users.findByEmailIgnoreCase("admin@salomat.dev"))
                .thenReturn(Optional.of(admin));
        when(users.findByEmailIgnoreCase("demo@salomat.dev"))
                .thenReturn(Optional.of(patient));
        when(users.save(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));
        when(encoder.encode("new-dev-password")).thenReturn("new-hash");
        when(doctors.findAll()).thenReturn(List.of());

        new DevDataSeeder(users, doctors, family, encoder, "new-dev-password").run();

        assertEquals("new-hash", admin.getPasswordHash());
        assertEquals("new-hash", patient.getPasswordHash());
        verify(users).save(admin);
        verify(users).save(patient);
    }
}
