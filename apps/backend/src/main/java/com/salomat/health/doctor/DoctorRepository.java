package com.salomat.health.doctor;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DoctorRepository extends JpaRepository<Doctor, Long> {
    Optional<Doctor> findByUserId(UUID userId);

    @Query(value = """
        SELECT d.*
        FROM doctors d
        JOIN users u ON u.id = d.user_id
        WHERE u.role = 'DOCTOR'
          AND ST_DWithin(
              d.location,
              CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography),
              :radiusMeters
          )
        ORDER BY ST_Distance(
            d.location,
            CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography)
        )
        LIMIT 1
        """, nativeQuery = true)
    List<Doctor> findNearestDoctorsWithAccounts(
            @Param("lat") double lat,
            @Param("lon") double lon,
            @Param("radiusMeters") double radiusMeters,
            @Param("limit") int limit);

    @Query("select distinct d.specialization from Doctor d order by d.specialization")
    List<String> findDistinctSpecializations();

    /** Distance filtering and sorting are done by PostGIS (uses the GIST index), not in Java. */
    @Query(value = """
        SELECT d.id AS "id", d.full_name AS "fullName", d.specialization AS "specialization",
               d.clinic_name AS "clinicName", d.rating AS "rating",
               d.consultation_price AS "consultationPrice",
               d.latitude AS "latitude", d.longitude AS "longitude",
               ST_Distance(d.location, CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography)) / 1000.0
                   AS "distanceKm"
        FROM doctors d
        WHERE ST_DWithin(d.location, CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography), :radiusMeters)
          AND (CAST(:specialization AS text) IS NULL OR d.specialization = CAST(:specialization AS text))
        ORDER BY "distanceKm"
        LIMIT :limit
        """, nativeQuery = true)
    List<NearbyDoctor> findNearby(@Param("lat") double lat, @Param("lon") double lon,
                                  @Param("radiusMeters") double radiusMeters,
                                  @Param("specialization") String specialization,
                                  @Param("limit") int limit);
}
