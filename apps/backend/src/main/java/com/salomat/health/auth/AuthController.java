package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.*;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {
    private final AuthService service;
    private final DoctorOnboardingService doctorOnboarding;
    private final SmsVerificationService smsVerification;

    public AuthController(AuthService service, DoctorOnboardingService doctorOnboarding,
                          SmsVerificationService smsVerification) {
        this.service = service;
        this.doctorOnboarding = doctorOnboarding;
        this.smsVerification = smsVerification;
    }

    @PostMapping("/registration/request-code")
    public SmsCodeChallenge requestRegistrationCode(@Valid @RequestBody RequestSmsCodeRequest req) {
        return smsVerification.requestCode(req);
    }

    @PostMapping("/registration/verify-code")
    public SmsVerificationTicket verifyRegistrationCode(@Valid @RequestBody VerifySmsCodeRequest req) {
        return smsVerification.verifyCode(req);
    }

    @PostMapping("/register")
    public TokenResponse register(@Valid @RequestBody RegisterRequest req) { return service.register(req); }

    @PostMapping("/login")
    public TokenResponse login(@Valid @RequestBody LoginRequest req) { return service.login(req); }

    @PostMapping("/refresh")
    public TokenResponse refresh(@Valid @RequestBody RefreshRequest req) { return service.refresh(req); }

    @PostMapping("/register-doctor")
    @ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    public DoctorRegistrationReceipt registerDoctor(@Valid @RequestBody DoctorRegistrationRequest req) {
        return doctorOnboarding.registerDoctor(req);
    }

    @PostMapping("/accept-doctor-invitation")
    public TokenResponse acceptDoctorInvitation(@Valid @RequestBody AcceptDoctorInvitationRequest req) {
        return doctorOnboarding.acceptInvitation(req);
    }
}
