package com.salomat.health.document;

import com.salomat.health.user.User;
import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

/** Metadata only. The file itself is in FileStorage. */
@Getter
@Setter
@Entity
@Table(name = "medical_documents")
public class MedicalDocument {
    @Id
    private UUID id = UUID.randomUUID();
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "owner_id")
    private User owner;
    @Column(name = "original_name", nullable = false)
    private String originalName;
    @Column(name = "content_type", nullable = false)
    private String contentType;
    @Column(name = "size_bytes", nullable = false)
    private long sizeBytes;
    @Column(name = "storage_key", nullable = false)
    private String storageKey;
    @Column(name = "uploaded_at", nullable = false)
    private Instant uploadedAt = Instant.now();
}
