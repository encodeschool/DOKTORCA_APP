package com.salomat.health.place;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PlaceRepository extends JpaRepository<Place, Long> {
    long countByType(String type);

    @Query(value = """
        SELECT p.id AS "id", p.type AS "type", p.name AS "name", p.address AS "address", p.phone AS "phone",
               p.opening_hours AS "openingHours", p.website AS "website", p.email AS "email",
               p.latitude AS "latitude", p.longitude AS "longitude",
               ST_Distance(p.location, CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography)) / 1000.0 AS "distanceKm"
        FROM places p
        WHERE ST_DWithin(p.location, CAST(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326) AS geography), :radiusMeters)
          AND (CAST(:type AS text) IS NULL OR p.type = CAST(:type AS text))
        ORDER BY "distanceKm"
        LIMIT :limit
        """, nativeQuery = true)
    List<NearbyPlace> findNearby(@Param("lat") double lat, @Param("lon") double lon,
                                 @Param("radiusMeters") double radiusMeters, @Param("type") String type,
                                 @Param("limit") int limit);
}
