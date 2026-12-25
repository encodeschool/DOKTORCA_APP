package com.salomat.health.catalog;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/pharmacy-catalog")
public class PharmacyCatalogController {
    private final JdbcTemplate jdbc;
    private final OsonAptekaCatalogService osonCatalog;

    public PharmacyCatalogController(JdbcTemplate jdbc, OsonAptekaCatalogService osonCatalog) {
        this.jdbc = jdbc;
        this.osonCatalog = osonCatalog;
    }

    @GetMapping
    public List<CatalogOffer> search(
            @RequestParam(required = false) String query,
            @RequestParam(required = false) Long placeId,
            @RequestParam(required = false) Double latitude,
            @RequestParam(required = false) Double longitude,
            @RequestParam(defaultValue = "50") int limit) {
        if ((latitude == null) != (longitude == null)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Provide both latitude and longitude to calculate distances");
        }
        if (latitude != null && (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Coordinates are out of range");
        }
        String normalizedQuery = query == null || query.isBlank() ? null : query.trim();
        int safeLimit = Math.min(Math.max(limit, 1), 200);
        if (normalizedQuery != null && osonCatalog.hasAuthorizedAccess()) {
            osonCatalog.syncSearch(normalizedQuery, safeLimit, latitude, longitude);
        }
        return searchCached(normalizedQuery, placeId, latitude, longitude, safeLimit);
    }

    private List<CatalogOffer> searchCached(
            String normalizedQuery,
            Long placeId,
            Double latitude,
            Double longitude,
            int safeLimit) {
        return jdbc.query("""
                SELECT product.source AS source,
                       product.source_product_id AS source_product_id,
                       product.name AS product_name,
                       product.manufacturer AS manufacturer,
                       product.image_url AS image_url,
                       product.source_url AS product_url,
                       offer.price AS price,
                       offer.currency AS currency,
                       'PHARMACY_OFFER' AS price_type,
                       pharmacy.name AS pharmacy_name,
                       pharmacy.address AS pharmacy_address,
                       pharmacy.city AS pharmacy_city,
                       pharmacy.opening_hours AS opening_hours,
                       pharmacy.place_id AS place_id,
                       place.latitude AS latitude,
                       place.longitude AS longitude,
                       CASE WHEN CAST(? AS DOUBLE PRECISION) IS NULL OR place.id IS NULL THEN NULL
                            ELSE ST_Distance(place.location,
                                CAST(ST_SetSRID(ST_MakePoint(CAST(? AS DOUBLE PRECISION),
                                    CAST(? AS DOUBLE PRECISION)), 4326) AS geography)) / 1000.0
                       END AS distance_km,
                       offer.is_available AS is_available,
                       offer.source_synced_at AS last_seen_at
                FROM pharmacy_catalog_offers offer
                JOIN pharmacy_catalog_products product ON product.id = offer.product_id
                JOIN pharmacy_catalog_pharmacies pharmacy ON pharmacy.id = offer.pharmacy_id
                LEFT JOIN places place ON place.id = pharmacy.place_id
                WHERE offer.source_synced_at >= now() - interval '168 hours'
                  AND offer.is_available = TRUE
                  AND (CAST(? AS BIGINT) IS NULL OR pharmacy.place_id = CAST(? AS BIGINT))
                  AND (CAST(? AS TEXT) IS NULL OR product.name ILIKE '%' || CAST(? AS TEXT) || '%')
                UNION ALL
                SELECT product.source AS source,
                       product.source_product_id AS source_product_id,
                       product.name AS product_name,
                       product.manufacturer AS manufacturer,
                       product.image_url AS image_url,
                       product.source_url AS product_url,
                       product.reference_price AS price,
                       'UZS' AS currency,
                       'PUBLIC_STARTING_PRICE' AS price_type,
                       NULL::TEXT AS pharmacy_name,
                       NULL::TEXT AS pharmacy_address,
                       NULL::TEXT AS pharmacy_city,
                       NULL::TEXT AS opening_hours,
                       NULL::BIGINT AS place_id,
                       NULL::DOUBLE PRECISION AS latitude,
                       NULL::DOUBLE PRECISION AS longitude,
                       NULL::DOUBLE PRECISION AS distance_km,
                       FALSE AS is_available,
                       product.last_seen_at AS last_seen_at
                FROM pharmacy_catalog_products product
                WHERE product.reference_price IS NOT NULL
                  AND product.last_seen_at >= now() - interval '24 hours'
                  AND CAST(? AS BIGINT) IS NULL
                  AND (CAST(? AS TEXT) IS NULL OR product.name ILIKE '%' || CAST(? AS TEXT) || '%')
                  AND NOT EXISTS (
                      SELECT 1
                      FROM pharmacy_catalog_offers offer
                      WHERE offer.product_id = product.id
                        AND offer.is_available = TRUE
                        AND offer.source_synced_at >= now() - interval '168 hours'
                  )
                ORDER BY last_seen_at DESC, product_name, pharmacy_name NULLS LAST
                LIMIT ?
                """, this::mapOffer, latitude, longitude, latitude, placeId, placeId,
                normalizedQuery, normalizedQuery, placeId, normalizedQuery, normalizedQuery, safeLimit);
    }

    @GetMapping("/sync-status")
    public SyncStatus syncStatus() {
        List<SyncStatus> rows = jdbc.query("""
                SELECT source, started_at, completed_at, succeeded, products_seen, offers_seen, error_message
                FROM pharmacy_catalog_sync_state
                WHERE source = 'OSONAPTEKA'
                """, (rs, rowNum) -> new SyncStatus(
                rs.getString("source"),
                rs.getObject("started_at", OffsetDateTime.class),
                rs.getObject("completed_at", OffsetDateTime.class),
                (Boolean) rs.getObject("succeeded"),
                rs.getInt("products_seen"),
                rs.getInt("offers_seen"),
                rs.getString("error_message")));
        return rows.isEmpty() ? null : rows.get(0);
    }

    private CatalogOffer mapOffer(ResultSet rs, int rowNum) throws SQLException {
        return new CatalogOffer(
                rs.getString("source"),
                rs.getString("source_product_id"),
                rs.getString("product_name"),
                rs.getString("manufacturer"),
                rs.getString("image_url"),
                rs.getString("product_url"),
                rs.getBigDecimal("price"),
                rs.getString("currency"),
                rs.getString("price_type"),
                rs.getString("pharmacy_name"),
                rs.getString("pharmacy_address"),
                rs.getString("pharmacy_city"),
                rs.getString("opening_hours"),
                nullableLong(rs, "place_id"),
                nullableDouble(rs, "latitude"),
                nullableDouble(rs, "longitude"),
                nullableDouble(rs, "distance_km"),
                rs.getBoolean("is_available"),
                rs.getObject("last_seen_at", OffsetDateTime.class));
    }

    private Long nullableLong(ResultSet rs, String column) throws SQLException {
        Object value = rs.getObject(column);
        return value == null ? null : ((Number) value).longValue();
    }

    private Double nullableDouble(ResultSet rs, String column) throws SQLException {
        Object value = rs.getObject(column);
        return value == null ? null : ((Number) value).doubleValue();
    }

    public record CatalogOffer(String source, String sourceProductId, String name, String manufacturer,
                               String imageUrl, String productUrl, BigDecimal price, String currency,
                               String priceType,
                               String pharmacyName, String pharmacyAddress, String pharmacyCity,
                               String openingHours, Long placeId, Double latitude, Double longitude,
                               Double distanceKm, boolean available,
                               OffsetDateTime lastSeenAt) {}

    public record SyncStatus(String source, OffsetDateTime startedAt, OffsetDateTime completedAt,
                             Boolean succeeded, int productsSeen, int offersSeen, String errorMessage) {}
}
