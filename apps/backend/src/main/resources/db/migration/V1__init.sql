CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE users (
    id            UUID PRIMARY KEY,
    email         VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(100) NOT NULL,
    full_name     VARCHAR(150) NOT NULL,
    role          VARCHAR(30)  NOT NULL,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE doctors (
    id                 BIGSERIAL PRIMARY KEY,
    full_name          VARCHAR(150) NOT NULL,
    specialization     VARCHAR(80)  NOT NULL,
    clinic_name        VARCHAR(150) NOT NULL,
    address            VARCHAR(255),
    city               VARCHAR(80),
    latitude           DOUBLE PRECISION NOT NULL,
    longitude          DOUBLE PRECISION NOT NULL,
    rating             NUMERIC(2,1) NOT NULL DEFAULT 0,
    reviews_count      INT NOT NULL DEFAULT 0,
    experience_years   INT NOT NULL DEFAULT 0,
    consultation_price NUMERIC(12,2) NOT NULL DEFAULT 0,
    languages          VARCHAR(100),
    online_available   BOOLEAN NOT NULL DEFAULT FALSE,
    -- Computed by PostgreSQL so distance queries stay in the database.
    location GEOGRAPHY(Point, 4326) GENERATED ALWAYS AS
        (ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography) STORED
);
CREATE INDEX idx_doctors_location ON doctors USING GIST (location);
CREATE INDEX idx_doctors_specialization ON doctors (specialization);

CREATE TABLE appointments (
    id         UUID PRIMARY KEY,
    patient_id UUID   NOT NULL REFERENCES users(id),
    doctor_id  BIGINT NOT NULL REFERENCES doctors(id),
    starts_at  TIMESTAMPTZ NOT NULL,
    type       VARCHAR(20) NOT NULL,
    status     VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (doctor_id, starts_at)
);
CREATE INDEX idx_appointments_patient ON appointments (patient_id, starts_at);
