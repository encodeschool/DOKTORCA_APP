package com.salomat.health.doctor;

import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

public interface DoctorApplicationRepository extends JpaRepository<DoctorApplication, Long> {
    List<DoctorApplication> findAllByStatusOrderBySubmittedAtAsc(DoctorApplication.Status status);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from DoctorApplication a where a.id = :id and a.status = :status")
    Optional<DoctorApplication> findByIdAndStatusForUpdate(
            @Param("id") Long id, @Param("status") DoctorApplication.Status status);
    long countByStatus(DoctorApplication.Status status);
}
