package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.RequestSmsCodeRequest;
import com.salomat.health.auth.AuthDtos.SmsCodeChallenge;
import com.salomat.health.auth.AuthDtos.SmsVerificationTicket;
import com.salomat.health.auth.AuthDtos.VerificationPurpose;
import com.salomat.health.auth.AuthDtos.VerifySmsCodeRequest;
import com.salomat.health.common.BusinessException;
import com.salomat.health.user.UserRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SmsVerificationService {
    private static final Duration CODE_TTL = Duration.ofMinutes(10);
    private static final Duration TICKET_TTL = Duration.ofMinutes(20);
    private static final Duration RESEND_COOLDOWN = Duration.ofSeconds(60);
    private static final Duration SEND_WINDOW = Duration.ofHours(1);
    private static final int MAX_SENDS_PER_HOUR = 3;
    private static final int MAX_CODE_ATTEMPTS = 5;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final UserRepository users;
    private final SmsVerificationChallengeRepository challenges;
    private final PasswordEncoder encoder;
    private final SmsGatewayService gateway;

    public SmsVerificationService(
            UserRepository users,
            SmsVerificationChallengeRepository challenges,
            PasswordEncoder encoder,
            SmsGatewayService gateway) {
        this.users = users;
        this.challenges = challenges;
        this.encoder = encoder;
        this.gateway = gateway;
    }

    @Transactional
    public SmsCodeChallenge requestCode(RequestSmsCodeRequest request) {
        gateway.requireConfigured();
        String email = normalizeEmail(request.email());
        String phoneNumber = request.phoneNumber().trim();

        if (users.existsByEmailIgnoreCase(email)) {
            throw new BusinessException(HttpStatus.CONFLICT, "EMAIL_TAKEN",
                    "Email is already registered");
        }
        if (users.existsByPhoneNumber(phoneNumber)) {
            throw new BusinessException(HttpStatus.CONFLICT, "PHONE_TAKEN",
                    "Phone number is already registered");
        }

        Instant now = Instant.now();
        challenges.deleteByCreatedAtBefore(now.minus(Duration.ofDays(2)));
        long recentSends =
                challenges.countByPhoneNumberAndCreatedAtAfter(phoneNumber, now.minus(SEND_WINDOW));
        if (recentSends >= MAX_SENDS_PER_HOUR) {
            throw new BusinessException(HttpStatus.TOO_MANY_REQUESTS, "SMS_RATE_LIMITED",
                    "Too many verification messages. Try again later.");
        }
        challenges.findFirstByPhoneNumberAndCreatedAtAfterOrderByCreatedAtDesc(
                        phoneNumber, now.minus(RESEND_COOLDOWN))
                .ifPresent(challenge -> {
                    throw new BusinessException(HttpStatus.TOO_MANY_REQUESTS, "SMS_RESEND_WAIT",
                            "Wait before requesting another verification code.");
                });

        String code = String.format(Locale.ROOT, "%06d", RANDOM.nextInt(1_000_000));
        SmsVerificationChallenge challenge = new SmsVerificationChallenge();
        challenge.setEmail(email);
        challenge.setPhoneNumber(phoneNumber);
        challenge.setPurpose(request.purpose());
        challenge.setCodeHash(encoder.encode(code));
        challenge.setExpiresAt(now.plus(CODE_TTL));
        challenges.save(challenge);

        gateway.enqueue(phoneNumber,
                "Salomat verification code: " + code + ". It expires in 10 minutes.");
        return new SmsCodeChallenge(challenge.getId().toString(), challenge.getExpiresAt());
    }

    @Transactional(noRollbackFor = BusinessException.class)
    public SmsVerificationTicket verifyCode(VerifySmsCodeRequest request) {
        UUID challengeId;
        try {
            challengeId = UUID.fromString(request.challengeId());
        } catch (IllegalArgumentException e) {
            throw invalidCode();
        }

        SmsVerificationChallenge challenge = challenges.findByIdForUpdate(challengeId)
                .orElseThrow(SmsVerificationService::invalidCode);
        Instant now = Instant.now();
        if (challenge.getVerifiedAt() != null
                || challenge.getConsumedAt() != null
                || !challenge.getExpiresAt().isAfter(now)
                || challenge.getAttempts() >= MAX_CODE_ATTEMPTS) {
            throw invalidCode();
        }
        if (!encoder.matches(request.code(), challenge.getCodeHash())) {
            challenge.setAttempts(challenge.getAttempts() + 1);
            challenges.save(challenge);
            throw invalidCode();
        }

        String verificationToken = newToken();
        challenge.setVerifiedAt(now);
        challenge.setTicketHash(hash(verificationToken));
        challenge.setTicketExpiresAt(now.plus(TICKET_TTL));
        challenges.save(challenge);
        return new SmsVerificationTicket(verificationToken);
    }

    @Transactional
    public void consume(
            String verificationToken,
            String email,
            String phoneNumber,
            VerificationPurpose purpose) {
        SmsVerificationChallenge challenge = challenges
                .findByTicketHashForUpdate(hash(verificationToken))
                .orElseThrow(SmsVerificationService::invalidTicket);
        Instant now = Instant.now();
        if (challenge.getConsumedAt() != null
                || challenge.getVerifiedAt() == null
                || challenge.getTicketExpiresAt() == null
                || !challenge.getTicketExpiresAt().isAfter(now)
                || challenge.getPurpose() != purpose
                || !challenge.getEmail().equals(normalizeEmail(email))
                || !challenge.getPhoneNumber().equals(phoneNumber.trim())) {
            throw invalidTicket();
        }
        challenge.setConsumedAt(now);
        challenges.save(challenge);
    }

    private static BusinessException invalidCode() {
        return new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_SMS_CODE",
                "The code is invalid or expired. Request a new code and try again.");
    }

    private static BusinessException invalidTicket() {
        return new BusinessException(HttpStatus.BAD_REQUEST, "SMS_VERIFICATION_REQUIRED",
                "Verify the phone number before continuing.");
    }

    private static String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static String newToken() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private static String hash(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 is required by the Java runtime", e);
        }
    }
}
