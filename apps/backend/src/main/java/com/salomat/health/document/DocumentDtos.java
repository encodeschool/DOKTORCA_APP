package com.salomat.health.document;

import java.time.Instant;
import java.util.UUID;

public final class DocumentDtos {
    private DocumentDtos() {}

    public record DocumentResponse(UUID id, String name, String contentType, long sizeBytes, Instant uploadedAt) {}
}
