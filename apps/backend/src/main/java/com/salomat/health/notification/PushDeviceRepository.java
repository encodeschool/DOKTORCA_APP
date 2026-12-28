package com.salomat.health.notification;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PushDeviceRepository extends JpaRepository<PushDevice, UUID> {
    List<PushDevice> findByUserId(UUID userId);
    Optional<PushDevice> findByToken(String token);
}
