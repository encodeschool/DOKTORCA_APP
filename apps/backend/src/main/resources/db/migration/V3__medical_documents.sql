CREATE TABLE medical_documents (
    id            UUID PRIMARY KEY,
    owner_id      UUID NOT NULL REFERENCES users(id),
    original_name VARCHAR(255) NOT NULL,
    content_type  VARCHAR(100) NOT NULL,
    size_bytes    BIGINT NOT NULL,
    storage_key   VARCHAR(64) NOT NULL UNIQUE,
    uploaded_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_documents_owner ON medical_documents (owner_id, uploaded_at DESC);
