package com.salomat.health.audit;

import com.salomat.health.user.User;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** Writes one audit row whenever someone reads or changes another person's medical data. */
@Service
public class AuditService {
    private final AuditLogRepository repository;

    public AuditService(AuditLogRepository repository) { this.repository = repository; }

    public void record(User actor, String action, UUID ownerId, String resource) {
        AuditLog log = new AuditLog();
        log.setActorId(actor.getId());
        log.setActorEmail(actor.getEmail());
        log.setAction(action);
        log.setSubjectOwnerId(ownerId);
        log.setResource(resource);
        repository.save(log);
    }
}
