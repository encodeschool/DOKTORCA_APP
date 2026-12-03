package com.salomat.health.document;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MedicalDocumentRepository extends JpaRepository<MedicalDocument, UUID> {
    List<MedicalDocument> findByOwnerEmailIgnoreCaseOrderByUploadedAtDesc(String email);
}
