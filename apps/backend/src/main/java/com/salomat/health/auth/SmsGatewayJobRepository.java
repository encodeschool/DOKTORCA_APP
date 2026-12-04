package com.salomat.health.auth;

import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SmsGatewayJobRepository extends JpaRepository<SmsGatewayJob, UUID> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        select j from SmsGatewayJob j
        where (j.status = com.salomat.health.auth.SmsGatewayJob.Status.QUEUED
               and j.availableAt <= :now)
           or (j.status = com.salomat.health.auth.SmsGatewayJob.Status.CLAIMED
               and j.claimedAt <= :staleBefore)
        order by j.createdAt asc
        """)
    List<SmsGatewayJob> findClaimable(
            @Param("now") Instant now,
            @Param("staleBefore") Instant staleBefore,
            Pageable pageable);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select j from SmsGatewayJob j where j.id = :id")
    Optional<SmsGatewayJob> findByIdForUpdate(@Param("id") UUID id);

    void deleteByCreatedAtBeforeAndStatus(Instant before, SmsGatewayJob.Status status);
}
