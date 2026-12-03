package com.salomat.health.review;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ReviewRepository extends JpaRepository<Review, java.util.UUID> {
    List<Review> findTop50ByDoctorIdOrderByCreatedAtDesc(Long doctorId);

    @Query("select avg(r.rating) from Review r where r.doctorId = :doctorId")
    Double averageRating(@Param("doctorId") Long doctorId);

    long countByDoctorId(Long doctorId);

    boolean existsByAppointmentId(java.util.UUID appointmentId);
}
