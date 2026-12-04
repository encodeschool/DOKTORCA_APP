package com.salomat.health.auth;

import com.salomat.health.auth.AuthDtos.VerificationPurpose;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SmsVerificationChallengeRepository
        extends JpaRepository<SmsVerificationChallenge, UUID> {
    long countByPhoneNumberAndCreatedAtAfter(String phoneNumber, Instant since);

    Optional<SmsVerificationChallenge> findFirstByPhoneNumberAndCreatedAtAfterOrderByCreatedAtDesc(
            String phoneNumber, Instant since);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from SmsVerificationChallenge c where c.id = :id")
    Optional<SmsVerificationChallenge> findByIdForUpdate(@Param("id") UUID id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from SmsVerificationChallenge c where c.ticketHash = :ticketHash")
    Optional<SmsVerificationChallenge> findByTicketHashForUpdate(
            @Param("ticketHash") String ticketHash);

    void deleteByCreatedAtBefore(Instant before);
}
