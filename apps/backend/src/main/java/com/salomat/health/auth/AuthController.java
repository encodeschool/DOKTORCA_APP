package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.*;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {
    private final AuthService service;
    private final DoctorOnboardingService doctorOnboarding;

    public AuthController(AuthService service, DoctorOnboardingService doctorOnboarding) {
        this.service = service;
        this.doctorOnboarding = doctorOnboarding;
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
