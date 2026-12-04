ALTER TABLE users ADD COLUMN phone_number VARCHAR(16);
CREATE UNIQUE INDEX uq_users_phone_number ON users (phone_number) WHERE phone_number IS NOT NULL;

CREATE TABLE sms_verification_challenges (
    id UUID PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    phone_number VARCHAR(16) NOT NULL,
    purpose VARCHAR(20) NOT NULL,
    code_hash VARCHAR(100) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    attempts INT NOT NULL DEFAULT 0,
    verified_at TIMESTAMPTZ,
    ticket_hash VARCHAR(64),
    ticket_expires_at TIMESTAMPTZ,
    consumed_at TIMESTAMPTZ
);
CREATE INDEX idx_sms_challenge_phone_created
    ON sms_verification_challenges (phone_number, created_at DESC);
CREATE UNIQUE INDEX uq_sms_challenge_ticket
    ON sms_verification_challenges (ticket_hash) WHERE ticket_hash IS NOT NULL;

CREATE TABLE sms_gateway_jobs (
    id UUID PRIMARY KEY,
    phone_number VARCHAR(16) NOT NULL,
    message TEXT NOT NULL,
    status VARCHAR(16) NOT NULL,
    attempts INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    available_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    claimed_at TIMESTAMPTZ
);
CREATE INDEX idx_sms_gateway_jobs_queue
    ON sms_gateway_jobs (status, available_at, created_at);
