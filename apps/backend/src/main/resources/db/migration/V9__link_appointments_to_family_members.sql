ALTER TABLE appointments
    ADD COLUMN member_id UUID REFERENCES family_members(id) ON DELETE SET NULL;

CREATE INDEX idx_appointments_member ON appointments (member_id, starts_at);
