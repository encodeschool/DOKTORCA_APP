package com.salomat.health.emergency;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EmergencyProfileRepository extends JpaRepository<EmergencyProfile, UUID> {
    Optional<EmergencyProfile> findByQrToken(String token);
}
