package com.salomat.health.health;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MeasurementRepository extends JpaRepository<Measurement, UUID> {
    List<Measurement> findByMemberIdAndTypeOrderByMeasuredAt(UUID memberId, MeasurementType type);
    List<Measurement> findByMemberIdOrderByMeasuredAtDesc(UUID memberId);
}
