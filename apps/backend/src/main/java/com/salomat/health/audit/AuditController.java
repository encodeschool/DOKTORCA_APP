package com.salomat.health.audit;

import com.salomat.health.user.Users;
import java.security.Principal;
import java.time.Instant;
import java.util.List;
import org.springframework.data.domain.PageRequest;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/audit")
public class AuditController {
    public record AuditEntry(Instant at, String actor, String action, String resource) {}

    private final AuditLogRepository repository;
    private final Users users;

    public AuditController(AuditLogRepository repository, Users users) {
        this.repository = repository;
        this.users = users;
    }

    /** Who accessed MY data. */
    @GetMapping("/mine")
    public List<AuditEntry> mine(Principal me, @RequestParam(defaultValue = "0") int page) {
        var owner = users.require(me.getName());
        return repository.findBySubjectOwnerIdOrderByCreatedAtDesc(owner.getId(), PageRequest.of(page, 50))
                .map(a -> new AuditEntry(a.getCreatedAt(), a.getActorEmail(), a.getAction(), a.getResource()))
                .getContent();
    }
}
