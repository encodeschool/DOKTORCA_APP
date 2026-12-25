package com.salomat.health.catalog;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class PharmacyCatalogRepository {
    private static final String SOURCE = "OSONAPTEKA";
    private final JdbcTemplate jdbc;

    public PharmacyCatalogRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public long saveProduct(OsonAptekaParser.ProductPage product) {
        return jdbc.queryForObject("""
                INSERT INTO pharmacy_catalog_products
                    (source, source_product_id, name, manufacturer, image_url, reference_price, source_url, last_seen_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, now())
                ON CONFLICT (source, source_product_id) DO UPDATE SET
                    name = EXCLUDED.name,
                    manufacturer = EXCLUDED.manufacturer,
                    image_url = EXCLUDED.image_url,
                    reference_price = EXCLUDED.reference_price,
                    source_url = EXCLUDED.source_url,
                    last_seen_at = now()
                RETURNING id
                """, Long.class, SOURCE, product.sourceId(), product.name(), product.manufacturer(),
                product.imageUrl(), product.referencePrice(), product.sourceUrl());
    }

    public long savePharmacy(OsonAptekaParser.Offer offer) {
        Long pharmacyId = jdbc.queryForObject("""
                INSERT INTO pharmacy_catalog_pharmacies
                    (source, source_pharmacy_id, name, address, city, landmark, opening_hours,
                     image_url, source_url, last_seen_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, now())
                ON CONFLICT (source, source_pharmacy_id) DO UPDATE SET
                    name = EXCLUDED.name,
                    address = EXCLUDED.address,
                    city = EXCLUDED.city,
                    landmark = EXCLUDED.landmark,
                    opening_hours = EXCLUDED.opening_hours,
                    image_url = EXCLUDED.image_url,
                    source_url = EXCLUDED.source_url,
                    last_seen_at = now()
                RETURNING id
                """, Long.class, SOURCE, offer.pharmacySourceId(), offer.pharmacyName(), offer.address(),
                offer.city(), offer.landmark(), offer.openingHours(), offer.imageUrl(),
                offer.pharmacyUrl());

        jdbc.update("""
                UPDATE pharmacy_catalog_pharmacies catalog_pharmacy
                SET place_id = (
                    SELECT MIN(place.id)
                    FROM places place
                    WHERE place.type = 'PHARMACY'
                      AND lower(trim(place.name)) = lower(trim(catalog_pharmacy.name))
                      AND lower(trim(coalesce(place.address, ''))) = lower(trim(coalesce(catalog_pharmacy.address, '')))
                    HAVING count(*) = 1
                )
                WHERE catalog_pharmacy.id = ?
                  AND catalog_pharmacy.place_id IS NULL
                  AND (SELECT count(*)
                       FROM places place
                       WHERE place.type = 'PHARMACY'
                         AND lower(trim(place.name)) = lower(trim(catalog_pharmacy.name))
                         AND lower(trim(coalesce(place.address, ''))) = lower(trim(coalesce(catalog_pharmacy.address, '')))) = 1
                """, pharmacyId);
        return pharmacyId;
    }

    public void saveOffer(long productId, long pharmacyId, BigDecimal price, String sourceUrl,
                          OffsetDateTime sourceSyncedAt) {
        jdbc.update("""
                INSERT INTO pharmacy_catalog_offers
                    (product_id, pharmacy_id, price, currency, is_available, source_url, last_seen_at,
                     source_synced_at)
                VALUES (?, ?, ?, 'UZS', TRUE, ?, now(), coalesce(?, now()))
                ON CONFLICT (product_id, pharmacy_id) DO UPDATE SET
                    price = EXCLUDED.price,
                    is_available = TRUE,
                    source_url = EXCLUDED.source_url,
                    last_seen_at = now(),
                    source_synced_at = EXCLUDED.source_synced_at
                """, productId, pharmacyId, price, sourceUrl, sourceSyncedAt);
    }

    public void expireOffersForProduct(long productId, OffsetDateTime observedAfter) {
        jdbc.update("""
                UPDATE pharmacy_catalog_offers
                SET is_available = FALSE
                WHERE product_id = ?
                  AND is_available = TRUE
                  AND last_seen_at < ?
                """, productId, observedAfter);
    }

    public void startSync() {
        jdbc.update("""
                INSERT INTO pharmacy_catalog_sync_state (source, started_at, succeeded, error_message)
                VALUES (?, now(), NULL, NULL)
                ON CONFLICT (source) DO UPDATE SET
                    started_at = now(),
                    completed_at = NULL,
                    succeeded = NULL,
                    products_seen = 0,
                    offers_seen = 0,
                    error_message = NULL
                """, SOURCE);
    }

    public void completeSync(int productsSeen, int offersSeen) {
        jdbc.update("""
                UPDATE pharmacy_catalog_offers offer
                SET is_available = FALSE
                WHERE offer.is_available = TRUE
                  AND offer.last_seen_at < (
                      SELECT started_at
                      FROM pharmacy_catalog_sync_state
                      WHERE source = ?
                  )
                  AND EXISTS (
                      SELECT 1
                      FROM pharmacy_catalog_products product
                      WHERE product.id = offer.product_id
                        AND product.last_seen_at >= (
                            SELECT started_at
                            FROM pharmacy_catalog_sync_state
                            WHERE source = ?
                        )
                  )
                """, SOURCE, SOURCE);
        jdbc.update("""
                UPDATE pharmacy_catalog_sync_state
                SET completed_at = now(), succeeded = TRUE, products_seen = ?, offers_seen = ?, error_message = NULL
                WHERE source = ?
                """, productsSeen, offersSeen, SOURCE);
    }

    public void failSync(int productsSeen, int offersSeen, String errorMessage) {
        jdbc.update("""
                UPDATE pharmacy_catalog_sync_state
                SET completed_at = now(), succeeded = FALSE, products_seen = ?, offers_seen = ?, error_message = ?
                WHERE source = ?
                """, productsSeen, offersSeen, errorMessage, SOURCE);
    }
}
