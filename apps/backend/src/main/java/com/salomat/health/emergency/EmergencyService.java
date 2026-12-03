package com.salomat.health.emergency;

import com.salomat.health.audit.AuditService;
import com.salomat.health.common.BusinessException;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class EmergencyService {
    /** What the Health ID screen and the QR scan show. */
    public record HealthId(String fullName, String bloodGroup, String allergies, String medications,
                           String conditions, String contacts, String qrToken) {}

    public record UpdateRequest(String bloodGroup, String allergies, String medications, String conditions, String contacts) {}

    private final EmergencyProfileRepository repository;
    private final Users users;
    private final AuditService audit;

    public EmergencyService(EmergencyProfileRepository repository, Users users, AuditService audit) {
        this.repository = repository;
        this.users = users;
        this.audit = audit;
    }

    @Transactional
    public HealthId mine(String email) {
        User user = users.require(email);
        return toDto(user, profileFor(user));
    }

    @Transactional
    public HealthId update(String email, UpdateRequest req) {
        User user = users.require(email);
        EmergencyProfile p = profileFor(user);
        p.setBloodGroup(req.bloodGroup());
        p.setAllergies(req.allergies());
        p.setMedications(req.medications());
        p.setConditions(req.conditions());
        p.setContacts(req.contacts());
        return toDto(user, p);
    }

    /** Authorised healthcare staff scan the QR token. Every scan is audited. */
    @Transactional
    public HealthId scan(String staffEmail, String token) {
        EmergencyProfile p = repository.findByQrToken(token).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "HEALTH_ID_NOT_FOUND", "Health ID not found"));
        User owner = users.require(p.getUserId());
        audit.record(users.require(staffEmail), "HEALTH_ID_SCAN", owner.getId(), "emergency-profile");
        return toDto(owner, p);
    }

    private EmergencyProfile profileFor(User user) {
        return repository.findById(user.getId()).orElseGet(() -> {
            EmergencyProfile p = new EmergencyProfile();
            p.setUserId(user.getId());
            p.setQrToken(UUID.randomUUID().toString().replace("-", ""));
            return repository.save(p);
        });
    }

    private HealthId toDto(User u, EmergencyProfile p) {
        return new HealthId(u.getFullName(), p.getBloodGroup(), p.getAllergies(), p.getMedications(),
                p.getConditions(), p.getContacts(), p.getQrToken());
    }
}
