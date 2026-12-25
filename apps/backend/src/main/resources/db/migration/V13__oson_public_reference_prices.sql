ALTER TABLE pharmacy_catalog_products
    ADD COLUMN reference_price NUMERIC(14, 2) CHECK (reference_price >= 0);
