ALTER TABLE users ADD COLUMN phone VARCHAR(30);
ALTER TABLE doctors ADD COLUMN user_id UUID REFERENCES users(id);
ALTER TABLE appointments ADD COLUMN reminder_sent BOOLEAN NOT NULL DEFAULT FALSE;

CREATE TABLE family_members (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES users(id),
    full_name VARCHAR(150) NOT NULL,
    relation VARCHAR(20) NOT NULL,
    birth_date DATE,
    gender VARCHAR(10),
    blood_group VARCHAR(10),
    allergies TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_family_owner ON family_members (owner_id);

CREATE TABLE health_measurements (
    id UUID PRIMARY KEY,
    member_id UUID NOT NULL REFERENCES family_members(id) ON DELETE CASCADE,
    type VARCHAR(30) NOT NULL,
    value DOUBLE PRECISION NOT NULL,
    value2 DOUBLE PRECISION,
    measured_at TIMESTAMPTZ NOT NULL,
    source VARCHAR(20) NOT NULL DEFAULT 'MANUAL'
);
CREATE INDEX idx_measure_member ON health_measurements (member_id, type, measured_at);

CREATE TABLE vaccinations (
    id UUID PRIMARY KEY,
    member_id UUID NOT NULL REFERENCES family_members(id) ON DELETE CASCADE,
    vaccine VARCHAR(100) NOT NULL,
    given_on DATE NOT NULL,
    clinic VARCHAR(150),
    doctor VARCHAR(150),
    next_dose_on DATE,
    reminder_sent BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE timeline_events (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES users(id),
    member_id UUID,
    type VARCHAR(30) NOT NULL,
    title VARCHAR(200) NOT NULL,
    details TEXT,
    occurred_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX idx_timeline_owner ON timeline_events (owner_id, occurred_at DESC);

CREATE TABLE notifications (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    type VARCHAR(30) NOT NULL,
    title VARCHAR(200) NOT NULL,
    body TEXT,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_notif_user ON notifications (user_id, created_at DESC);

CREATE TABLE prescriptions (
    id UUID PRIMARY KEY,
    patient_id UUID NOT NULL REFERENCES users(id),
    doctor_id BIGINT NOT NULL REFERENCES doctors(id),
    notes TEXT,
    signature VARCHAR(64) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE prescription_items (
    prescription_id UUID NOT NULL REFERENCES prescriptions(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    dose VARCHAR(60),
    frequency VARCHAR(60),
    duration VARCHAR(60),
    instructions VARCHAR(255)
);

CREATE TABLE consents (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES users(id),
    grantee_id UUID NOT NULL REFERENCES users(id),
    scopes VARCHAR(200) NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE audit_logs (
    id BIGSERIAL PRIMARY KEY,
    actor_id UUID,
    actor_email VARCHAR(255) NOT NULL,
    action VARCHAR(60) NOT NULL,
    subject_owner_id UUID,
    resource VARCHAR(120),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_audit_owner ON audit_logs (subject_owner_id, created_at DESC);

CREATE TABLE messages (
    id UUID PRIMARY KEY,
    sender_id UUID NOT NULL REFERENCES users(id),
    recipient_id UUID NOT NULL REFERENCES users(id),
    body TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    sent_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_msg_pair ON messages (sender_id, recipient_id, sent_at);

CREATE TABLE reviews (
    id UUID PRIMARY KEY,
    appointment_id UUID NOT NULL UNIQUE REFERENCES appointments(id),
    patient_id UUID NOT NULL REFERENCES users(id),
    doctor_id BIGINT NOT NULL REFERENCES doctors(id),
    rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE emergency_profiles (
    user_id UUID PRIMARY KEY REFERENCES users(id),
    blood_group VARCHAR(10),
    allergies TEXT,
    medications TEXT,
    conditions TEXT,
    contacts TEXT,
    qr_token VARCHAR(64) NOT NULL UNIQUE
);

CREATE TABLE places (
    id BIGSERIAL PRIMARY KEY,
    type VARCHAR(20) NOT NULL,
    name VARCHAR(150) NOT NULL,
    address VARCHAR(255),
    city VARCHAR(80),
    phone VARCHAR(40),
    opening_hours VARCHAR(100),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    location GEOGRAPHY(Point, 4326) GENERATED ALWAYS AS
        (ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography) STORED
);
CREATE INDEX idx_places_location ON places USING GIST (location);
CREATE INDEX idx_places_type ON places (type);
