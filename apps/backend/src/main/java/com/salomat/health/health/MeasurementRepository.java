package com.salomat.health.health;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.time.Instant;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface MeasurementRepository extends JpaRepository<Measurement, UUID> {
    List<Measurement> findByMemberIdAndTypeOrderByMeasuredAt(UUID memberId, MeasurementType type);
    List<Measurement> findByMemberIdAndTypeAndMeasuredAtGreaterThanEqualOrderByMeasuredAt(
            UUID memberId, MeasurementType type, Instant measuredAt);
    List<Measurement> findByMemberIdOrderByMeasuredAtDesc(UUID memberId);
    Optional<Measurement> findFirstByMemberIdAndTypeAndSourceAndMeasuredAtGreaterThanEqualAndMeasuredAtLessThanOrderByMeasuredAtDesc(
            UUID memberId, MeasurementType type, String source, Instant start, Instant end);

    @Query(value = """
            SELECT COUNT(DISTINCT member_id)
            FROM health_measurements
            WHERE measured_at >= now() - INTERVAL '30 days'
              AND type IN ('HEIGHT', 'WEIGHT', 'STEP_COUNT', 'WATER_ML')
            """, nativeQuery = true)
    long countRecentlyActiveWellnessProfiles();

    @Query(value = """
            SELECT COUNT(*)
            FROM (
                SELECT DISTINCT ON (member_id) member_id
                FROM health_measurements
                WHERE type = 'WEIGHT'
                ORDER BY member_id, measured_at DESC, id DESC
            ) weight
            JOIN LATERAL (
                SELECT value
                FROM health_measurements
                WHERE member_id = weight.member_id AND type = 'HEIGHT'
                ORDER BY measured_at DESC, id DESC
                LIMIT 1
            ) height ON height.value > 0
            """, nativeQuery = true)
    long countProfilesWithBodyMeasurements();

    @Query(value = """
            SELECT AVG(weight.value / POWER(height.value / 100.0, 2))
            FROM (
                SELECT DISTINCT ON (member_id) member_id, value
                FROM health_measurements
                WHERE type = 'WEIGHT'
                ORDER BY member_id, measured_at DESC, id DESC
            ) weight
            JOIN LATERAL (
                SELECT value
                FROM health_measurements
                WHERE member_id = weight.member_id AND type = 'HEIGHT'
                ORDER BY measured_at DESC, id DESC
                LIMIT 1
            ) height ON height.value > 0
            """, nativeQuery = true)
    Double averageLatestBmi();

    @Query(value = """
            SELECT AVG(latest.value)
            FROM (
                SELECT DISTINCT ON (member_id) member_id, value
                FROM health_measurements
                WHERE type = 'STEP_COUNT'
                  AND measured_at >= CURRENT_DATE
                  AND measured_at < CURRENT_DATE + INTERVAL '1 day'
                ORDER BY member_id, measured_at DESC, id DESC
            ) latest
            """, nativeQuery = true)
    Double averageStepsToday();

    @Query(value = """
            SELECT COUNT(DISTINCT member_id)
            FROM health_measurements
            WHERE type = 'STEP_COUNT'
              AND measured_at >= CURRENT_DATE
              AND measured_at < CURRENT_DATE + INTERVAL '1 day'
            """, nativeQuery = true)
    long countProfilesWithStepsToday();

    @Query(value = """
            SELECT AVG(daily.total_ml)
            FROM (
                SELECT member_id, SUM(value) AS total_ml
                FROM health_measurements
                WHERE type = 'WATER_ML'
                  AND measured_at >= CURRENT_DATE
                  AND measured_at < CURRENT_DATE + INTERVAL '1 day'
                GROUP BY member_id
            ) daily
            """, nativeQuery = true)
    Double averageWaterMlToday();

    @Query(value = """
            SELECT COUNT(DISTINCT member_id)
            FROM health_measurements
            WHERE type = 'WATER_ML'
              AND measured_at >= CURRENT_DATE
              AND measured_at < CURRENT_DATE + INTERVAL '1 day'
            """, nativeQuery = true)
    long countProfilesWithWaterToday();
}
