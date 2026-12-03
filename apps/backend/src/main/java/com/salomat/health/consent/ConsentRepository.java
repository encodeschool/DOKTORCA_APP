package com.salomat.health.consent;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ConsentRepository extends JpaRepository<Consent, UUID> {
    List<Consent> findByOwnerIdOrderByCreatedAtDesc(UUID ownerId);
    List<Consent> findByOwnerIdAndGranteeId(UUID ownerId, UUID granteeId);
}
