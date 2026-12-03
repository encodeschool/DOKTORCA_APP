package com.salomat.health.auth;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

public final class AuthDtos {
    private AuthDtos() {}

    public record RegisterRequest(@Email @NotBlank String email,
                                  @Size(min = 8, max = 72) String password,
                                  @NotBlank String fullName) {}

    public record LoginRequest(@Email @NotBlank String email, @NotBlank String password) {}

    public record RefreshRequest(@NotBlank String refreshToken) {}

    public record TokenResponse(String accessToken, String refreshToken, String role) {}

    public record DoctorRegistrationRequest(
            @Email @NotBlank String email,
            @NotBlank @Size(min = 8, max = 72) String password,
            @NotBlank @Size(max = 150) String fullName,
            @NotBlank @Size(max = 80) String specialization,
            @NotBlank @Size(max = 150) String clinicName,
            @Size(max = 255) String address,
            @Size(max = 80) String city,
            @NotNull @DecimalMin("-90.0") @DecimalMax("90.0") Double latitude,
            @NotNull @DecimalMin("-180.0") @DecimalMax("180.0") Double longitude,
            @NotNull @Min(0) @Max(100) Integer experienceYears,
            @NotNull @DecimalMin("0.0") @Digits(integer = 10, fraction = 2) BigDecimal consultationPrice,
            @Size(max = 100) String languages,
            boolean onlineAvailable) {}

    public record DoctorRegistrationReceipt(String status, String message) {}

    public record AcceptDoctorInvitationRequest(
            @NotBlank String token,
            @NotBlank @Size(min = 8, max = 72) String password) {}
}
