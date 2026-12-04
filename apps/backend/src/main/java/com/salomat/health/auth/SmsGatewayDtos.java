package com.salomat.health.auth;

import jakarta.validation.constraints.NotNull;
import java.util.UUID;

public final class SmsGatewayDtos {
    private SmsGatewayDtos() {}

    public record SmsJob(UUID id, String phoneNumber, String message) {}

    public record SmsJobResult(@NotNull Boolean accepted) {}
}
