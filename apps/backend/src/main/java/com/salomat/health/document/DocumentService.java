package com.salomat.health.document;

import com.salomat.health.common.BusinessException;
import com.salomat.health.document.DocumentDtos.DocumentResponse;
import com.salomat.health.storage.FileStorage;
import com.salomat.health.user.UserRepository;
import java.io.IOException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class DocumentService {
    private static final Set<String> ALLOWED_TYPES = Set.of("application/pdf", "image/jpeg", "image/png");

    private final MedicalDocumentRepository documents;
    private final UserRepository users;
    private final FileStorage storage;

    public DocumentService(MedicalDocumentRepository documents, UserRepository users, FileStorage storage) {
        this.documents = documents;
        this.users = users;
        this.storage = storage;
    }

    @Transactional
    public DocumentResponse upload(String ownerEmail, MultipartFile file) throws IOException {
        String type = file.getContentType();
        if (file.isEmpty() || type == null || !ALLOWED_TYPES.contains(type)) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_FILE", "Only PDF, JPG and PNG files are allowed");
        }
        var doc = new MedicalDocument();
        doc.setOwner(users.findByEmailIgnoreCase(ownerEmail).orElseThrow());
        doc.setOriginalName(cleanName(file.getOriginalFilename()));
        doc.setContentType(type);
        doc.setSizeBytes(file.getSize());
        doc.setStorageKey(storage.save(file.getInputStream()));
        return toResponse(documents.save(doc));
    }

    @Transactional(readOnly = true)
    public List<DocumentResponse> list(String ownerEmail) {
        return documents.findByOwnerEmailIgnoreCaseOrderByUploadedAtDesc(ownerEmail).stream()
                .map(this::toResponse).toList();
    }

    /** Returns the document only if it belongs to the caller. */
    @Transactional(readOnly = true)
    public MedicalDocument getOwned(String ownerEmail, UUID id) {
        return documents.findById(id)
                .filter(d -> d.getOwner().getEmail().equalsIgnoreCase(ownerEmail))
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "DOCUMENT_NOT_FOUND", "Document not found"));
    }

    public byte[] read(MedicalDocument doc) throws IOException {
        return storage.load(doc.getStorageKey());
    }

    @Transactional
    public void delete(String ownerEmail, UUID id) throws IOException {
        MedicalDocument doc = getOwned(ownerEmail, id);
        storage.delete(doc.getStorageKey());
        documents.delete(doc);
    }

    private DocumentResponse toResponse(MedicalDocument d) {
        return new DocumentResponse(d.getId(), d.getOriginalName(), d.getContentType(), d.getSizeBytes(), d.getUploadedAt());
    }

    private String cleanName(String name) {
        String base = name == null ? "document" : name.replaceAll("[^A-Za-z0-9._ -]", "_");
        return base.length() > 120 ? base.substring(0, 120) : base;
    }
}
