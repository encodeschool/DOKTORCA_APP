package com.salomat.health.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.auth.AuthDtos.RequestSmsCodeRequest;
import com.salomat.health.auth.AuthDtos.VerificationPurpose;
import com.salomat.health.auth.AuthDtos.VerifySmsCodeRequest;
import com.salomat.health.user.UserRepository;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.security.crypto.password.PasswordEncoder;

class SmsVerificationServiceTest {
    private static final String EMAIL = "patient@example.com";
    private static final String PHONE = "+998901234567";

    private final UserRepository users = mock(UserRepository.class);
    private final SmsVerificationChallengeRepository challenges =
            mock(SmsVerificationChallengeRepository.class);
    private final PasswordEncoder encoder = mock(PasswordEncoder.class);
    private final SmsGatewayService gateway = mock(SmsGatewayService.class);
    private final SmsVerificationService service =
            new SmsVerificationService(users, challenges, encoder, gateway);

    @Test
    void issuesSingleUseTicketBoundToVerifiedPhoneAndEmail() {
        when(challenges.findFirstByPhoneNumberAndCreatedAtAfterOrderByCreatedAtDesc(
                eq(PHONE), any(Instant.class))).thenReturn(Optional.empty());
        when(encoder.encode(anyString())).thenReturn("code-hash");

        var response = service.requestCode(
                new RequestSmsCodeRequest(EMAIL, PHONE, VerificationPurpose.PATIENT));

        ArgumentCaptor<SmsVerificationChallenge> challengeCaptor =
                ArgumentCaptor.forClass(SmsVerificationChallenge.class);
        verify(challenges).save(challengeCaptor.capture());
        SmsVerificationChallenge challenge = challengeCaptor.getValue();
        ArgumentCaptor<String> smsCaptor = ArgumentCaptor.forClass(String.class);
        verify(gateway).enqueue(eq(PHONE), smsCaptor.capture());
        Matcher codeMatch = Pattern.compile("([0-9]{6})").matcher(smsCaptor.getValue());
        assertTrue(codeMatch.find());
        String code = codeMatch.group(1);

        when(challenges.findByIdForUpdate(UUID.fromString(response.challengeId())))
                .thenReturn(Optional.of(challenge));
        when(encoder.matches(code, "code-hash")).thenReturn(true);
        var ticket = service.verifyCode(
                new VerifySmsCodeRequest(response.challengeId(), code));

        assertNotNull(challenge.getVerifiedAt());
        assertNotEquals(ticket.verificationToken(), challenge.getTicketHash());
        when(challenges.findByTicketHashForUpdate(anyString()))
                .thenReturn(Optional.of(challenge));
        service.consume(ticket.verificationToken(), EMAIL, PHONE, VerificationPurpose.PATIENT);

        assertNotNull(challenge.getConsumedAt());
        verify(challenges, times(3)).save(challenge);
    }
}
