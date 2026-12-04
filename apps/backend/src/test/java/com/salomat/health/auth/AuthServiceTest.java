package com.salomat.health.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.family.FamilyService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import java.util.Optional;
import org.mockito.ArgumentCaptor;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

class AuthServiceTest {
    private final UserRepository users = mock(UserRepository.class);
    private final PasswordEncoder encoder = mock(PasswordEncoder.class);
    private final JwtService jwt = mock(JwtService.class);
    private final FamilyService family = mock(FamilyService.class);
    private final SmsVerificationService smsVerification = mock(SmsVerificationService.class);
    private final AuthService service =
            new AuthService(users, encoder, jwt, family, smsVerification);

    @Test
    void loginTrimsEmailBeforeLookingUpAccount() {
        User user = new User();
        user.setEmail("patient@example.com");
        user.setPasswordHash("stored-hash");
        user.setRole(Role.PATIENT);
        when(users.findByEmailIgnoreCase("patient@example.com"))
                .thenReturn(Optional.of(user));
        when(encoder.matches("correct-password", "stored-hash")).thenReturn(true);
        when(jwt.accessToken("patient@example.com", "PATIENT")).thenReturn("access");
        when(jwt.refreshToken("patient@example.com", "PATIENT")).thenReturn("refresh");

        var result = service.login(
                new AuthDtos.LoginRequest("  patient@example.com  ", "correct-password"));

        verify(users).findByEmailIgnoreCase("patient@example.com");
        assertNotNull(result.accessToken());
    }

    @Test
    void registrationConsumesPatientTicketAndSignsInWithVerifiedPhone() {
        when(users.existsByEmailIgnoreCase("patient@example.com")).thenReturn(false);
        when(encoder.encode("secure-password")).thenReturn("password-hash");
        when(jwt.accessToken("patient@example.com", "PATIENT")).thenReturn("access");
        when(jwt.refreshToken("patient@example.com", "PATIENT")).thenReturn("refresh");

        var result = service.register(new AuthDtos.RegisterRequest(
                " Patient@Example.com ", "secure-password", "Patient Example",
                "+998901234567", "verified-ticket"));

        verify(smsVerification).consume("verified-ticket", "patient@example.com",
                "+998901234567", AuthDtos.VerificationPurpose.PATIENT);
        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(users).save(userCaptor.capture());
        assertEquals("+998901234567", userCaptor.getValue().getPhoneNumber());
        assertEquals("PATIENT", result.role());
        assertEquals("access", result.accessToken());
        verify(family).createSelf(userCaptor.getValue());
    }
}
