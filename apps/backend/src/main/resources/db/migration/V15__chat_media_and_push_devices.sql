ALTER TABLE messages
    ADD COLUMN media_storage_key VARCHAR(36),
    ADD COLUMN media_type VARCHAR(80),
    ADD COLUMN media_name VARCHAR(120),
    ADD COLUMN media_size BIGINT;

CREATE TABLE push_devices (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token VARCHAR(4096) NOT NULL UNIQUE,
    platform VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_push_devices_user ON push_devices(user_id);
