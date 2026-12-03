package com.salomat.health.doctor;

import java.util.Optional;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DoctorInvitationRepository extends JpaRepository<DoctorInvitation, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select i from DoctorInvitation i where i.tokenHash = :tokenHash")
    Optional<DoctorInvitation> findByTokenHashForUpdate(@Param("tokenHash") String tokenHash);
}
