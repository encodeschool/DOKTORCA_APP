package com.salomat.health.timeline;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TimelineRepository extends JpaRepository<TimelineEvent, UUID> {
    List<TimelineEvent> findByOwnerIdOrderByOccurredAtDesc(UUID ownerId, Pageable pageable);
    List<TimelineEvent> findByOwnerIdAndMemberIdOrderByOccurredAtDesc(UUID ownerId, UUID memberId, Pageable pageable);
}
