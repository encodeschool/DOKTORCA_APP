package com.salomat.health.document;

import com.salomat.health.document.DocumentDtos.DocumentResponse;
import java.io.IOException;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

/** Upload, list, download and delete the caller's own medical documents. */
@RestController
@RequestMapping("/api/v1/documents")
public class DocumentController {
    private final DocumentService service;

    public DocumentController(DocumentService service) { this.service = service; }

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public DocumentResponse upload(Principal me, @RequestParam("file") MultipartFile file) throws IOException {
        return service.upload(me.getName(), file);
    }

    @GetMapping
    public List<DocumentResponse> list(Principal me) { return service.list(me.getName()); }

    @GetMapping("/{id}/content")
    public ResponseEntity<byte[]> download(Principal me, @PathVariable UUID id) throws IOException {
        MedicalDocument doc = service.getOwned(me.getName(), id);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(doc.getContentType()))
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + doc.getOriginalName() + "\"")
                .body(service.read(doc));
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(Principal me, @PathVariable UUID id) throws IOException { service.delete(me.getName(), id); }
}
