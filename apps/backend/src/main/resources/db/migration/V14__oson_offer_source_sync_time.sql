ALTER TABLE pharmacy_catalog_offers
    ADD COLUMN source_synced_at TIMESTAMPTZ NOT NULL DEFAULT now();

UPDATE pharmacy_catalog_offers
SET source_synced_at = last_seen_at;
