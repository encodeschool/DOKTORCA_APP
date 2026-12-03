package com.salomat.health.admin;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;

public final class AdminDtos {
    private AdminDtos() {}

    public enum PlaceType {
        CLINIC, HOSPITAL, LABORATORY, PHARMACY
    }

    public record DoctorRequest(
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
            boolean onlineAvailable,
            @Email @Size(max = 255) String email) {}

    public record PlaceRequest(
            @NotNull PlaceType type,
            @NotBlank @Size(max = 150) String name,
            @Size(max = 255) String address,
            @Size(max = 80) String city,
            @Size(max = 40) String phone,
            @Size(max = 100) String openingHours,
            @NotNull @DecimalMin("-90.0") @DecimalMax("90.0") Double latitude,
            @NotNull @DecimalMin("-180.0") @DecimalMax("180.0") Double longitude) {}

    public record DoctorSummary(
            Long id,
            String fullName,
            String specialization,
            String clinicName,
            String address,
            String city,
            double latitude,
            double longitude,
            BigDecimal rating,
            int reviewsCount,
            int experienceYears,
            BigDecimal consultationPrice,
            String languages,
            boolean onlineAvailable) {}

    public record DoctorApplicationSummary(
            Long id,
            String fullName,
            String email,
            String specialization,
            String clinicName,
            String address,
            String city,
            double latitude,
            double longitude,
            int experienceYears,
            BigDecimal consultationPrice,
            String languages,
            boolean onlineAvailable,
            Instant submittedAt) {}

    public record PlaceSummary(
            Long id,
            String type,
            String name,
            String address,
            String city,
            String phone,
            String openingHours,
            double latitude,
            double longitude) {}
}
