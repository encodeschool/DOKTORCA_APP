package com.salomat.health.maps;

public record MapSummary(
        long pharmacies,
        long laboratories,
        long clinics,
        long hospitals,
        long doctors,
        long users) {
}
