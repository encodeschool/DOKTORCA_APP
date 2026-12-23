CREATE TABLE pharmacy_catalog_products (
    id BIGSERIAL PRIMARY KEY,
    source VARCHAR(30) NOT NULL,
    source_product_id VARCHAR(255) NOT NULL,
    name TEXT NOT NULL,
    manufacturer TEXT,
    image_url TEXT,
    source_url TEXT NOT NULL,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (source, source_product_id)
);

CREATE TABLE pharmacy_catalog_pharmacies (
    id BIGSERIAL PRIMARY KEY,
    source VARCHAR(30) NOT NULL,
    source_pharmacy_id VARCHAR(255) NOT NULL,
    place_id BIGINT REFERENCES places(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    address TEXT,
    city TEXT,
    landmark TEXT,
    opening_hours TEXT,
    image_url TEXT,
    source_url TEXT NOT NULL,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (source, source_pharmacy_id)
);

CREATE INDEX idx_pharmacy_catalog_pharmacies_place
    ON pharmacy_catalog_pharmacies (place_id);

CREATE TABLE pharmacy_catalog_offers (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES pharmacy_catalog_products(id) ON DELETE CASCADE,
    pharmacy_id BIGINT NOT NULL REFERENCES pharmacy_catalog_pharmacies(id) ON DELETE CASCADE,
    price NUMERIC(14, 2) NOT NULL CHECK (price >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'UZS',
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    source_url TEXT NOT NULL,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (product_id, pharmacy_id)
);

CREATE INDEX idx_pharmacy_catalog_offers_product_freshness
    ON pharmacy_catalog_offers (product_id, last_seen_at DESC);
CREATE INDEX idx_pharmacy_catalog_offers_pharmacy_freshness
    ON pharmacy_catalog_offers (pharmacy_id, last_seen_at DESC);

CREATE TABLE pharmacy_catalog_sync_state (
    source VARCHAR(30) PRIMARY KEY,
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    succeeded BOOLEAN,
    products_seen INTEGER NOT NULL DEFAULT 0,
    offers_seen INTEGER NOT NULL DEFAULT 0,
    error_message TEXT
);

INSERT INTO pharmacy_catalog_sync_state (source)
VALUES ('OSONAPTEKA');
