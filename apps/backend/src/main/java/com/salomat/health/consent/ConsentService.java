package com.salomat.health.consent;

import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.DoctorService;
import com.salomat.health.user.Users;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ConsentService {
    public record GrantRequest(Long doctorId, List<String> scopes, int days) {}

    private final ConsentRepository repository;
    private final DoctorService doctors;
    private final Users users;

    public ConsentService(ConsentRepository repository, DoctorService doctors, Users users) {
        this.repository = repository;
        this.doctors = doctors;
        this.users = users;
    }

    @Transactional
    public Consent grant(String email, GrantRequest req) {
        var doctor = doctors.get(req.doctorId());
        if (doctor.getUserId() == null) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "DOCTOR_HAS_NO_ACCOUNT", "This doctor cannot receive records yet");
        }
        if (req.scopes() == null || req.scopes().isEmpty() || req.days() < 1 || req.days() > 365) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Choose scopes and 1-365 days");
        }
        var c = new Consent();
        c.setOwnerId(users.require(email).getId());
        c.setGranteeId(doctor.getUserId());
        c.setScopes(String.join(",", req.scopes()));
        c.setExpiresAt(Instant.now().plus(Duration.ofDays(req.days())));
        return repository.save(c);
    }

    @Transactional(readOnly = true)
    public List<Consent> mine(String email) {
        return repository.findByOwnerIdOrderByCreatedAtDesc(users.require(email).getId());
    }

    @Transactional
    public void revoke(String email, UUID id) {
        UUID ownerId = users.require(email).getId();
        repository.findById(id).filter(c -> c.getOwnerId().equals(ownerId)).ifPresent(c -> c.setRevokedAt(Instant.now()));
    }

    /** Throws 403 unless the grantee has an active consent covering this scope. */
    @Transactional(readOnly = true)
    public void assertAccess(String granteeEmail, UUID ownerId, String scope) {
        UUID granteeId = users.require(granteeEmail).getId();
        boolean allowed = repository.findByOwnerIdAndGranteeId(ownerId, granteeId).stream()
                .anyMatch(c -> c.isActive() && List.of(c.getScopes().split(",")).contains(scope));
        if (!allowed) {
            throw new BusinessException(HttpStatus.FORBIDDEN, "CONSENT_REQUIRED", "The patient has not given access to this data");
        }
    }
}
