CREATE TABLE doctor_applications (
    id BIGSERIAL PRIMARY KEY,
    user_id UUID NOT NULL UNIQUE REFERENCES users(id),
    specialization VARCHAR(80) NOT NULL,
    clinic_name VARCHAR(150) NOT NULL,
    address VARCHAR(255),
    city VARCHAR(80),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    experience_years INT NOT NULL,
    consultation_price NUMERIC(12,2) NOT NULL,
    languages VARCHAR(100),
    online_available BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    reviewed_at TIMESTAMPTZ
);
CREATE INDEX idx_doctor_applications_pending
    ON doctor_applications (submitted_at) WHERE status = 'PENDING';

CREATE TABLE doctor_invitations (
    id BIGSERIAL PRIMARY KEY,
    user_id UUID NOT NULL UNIQUE REFERENCES users(id),
    token_hash VARCHAR(64) NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX idx_doctors_user_id ON doctors (user_id) WHERE user_id IS NOT NULL;
