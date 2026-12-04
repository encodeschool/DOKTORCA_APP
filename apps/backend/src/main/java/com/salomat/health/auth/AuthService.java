package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.*;
import com.salomat.health.common.BusinessException;
import com.salomat.health.family.FamilyService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {
    private final UserRepository users;
    private final PasswordEncoder encoder;
    private final JwtService jwt;
    private final FamilyService family;
    private final SmsVerificationService smsVerification;

    public AuthService(UserRepository users, PasswordEncoder encoder, JwtService jwt,
                       FamilyService family, SmsVerificationService smsVerification) {
        this.family = family;
        this.users = users;
        this.encoder = encoder;
        this.jwt = jwt;
        this.smsVerification = smsVerification;
    }

    @Transactional
    public TokenResponse register(RegisterRequest req) {
        String email = req.email().trim().toLowerCase(Locale.ROOT);
        if (users.existsByEmailIgnoreCase(email)) {
            throw new BusinessException(HttpStatus.CONFLICT, "EMAIL_TAKEN", "Email is already registered");
        }
        smsVerification.consume(req.verificationToken(), email, req.phoneNumber(),
                VerificationPurpose.PATIENT);
        User user = new User();
        user.setEmail(email);
        user.setFullName(req.fullName());
        user.setPhoneNumber(req.phoneNumber().trim());
        user.setPasswordHash(encoder.encode(req.password()));
        user.setRole(Role.PATIENT);
        users.save(user);
        family.createSelf(user);   // every account starts with its own health profile
        return tokensFor(user);
    }

    public TokenResponse login(LoginRequest req) {
        User user = users.findByEmailIgnoreCase(req.email().trim())
                .filter(u -> encoder.matches(req.password(), u.getPasswordHash()))
                .orElseThrow(() -> new BusinessException(HttpStatus.UNAUTHORIZED, "BAD_CREDENTIALS",
                        "Wrong email or password"));
        if (user.getRole() == Role.DOCTOR_PENDING) {
            throw new BusinessException(HttpStatus.FORBIDDEN, "DOCTOR_APPROVAL_PENDING",
                    "Your doctor application is awaiting admin approval");
        }
        return tokensFor(user);
    }

    public TokenResponse refresh(RefreshRequest req) {
        try {
            Claims claims = jwt.parse(req.refreshToken());
            if (!"refresh".equals(claims.get("type"))) throw new JwtException("not a refresh token");
            User user = users.findByEmailIgnoreCase(claims.getSubject()).orElseThrow();
            return tokensFor(user);
        } catch (RuntimeException e) {
            throw new BusinessException(HttpStatus.UNAUTHORIZED, "INVALID_REFRESH_TOKEN", "Please sign in again");
        }
    }

    private TokenResponse tokensFor(User user) {
        String role = user.getRole().name();
        return new TokenResponse(jwt.accessToken(user.getEmail(), role),
                jwt.refreshToken(user.getEmail(), role), role);
    }
}
