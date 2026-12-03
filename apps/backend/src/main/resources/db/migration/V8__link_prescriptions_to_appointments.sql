ALTER TABLE prescriptions
    ADD COLUMN appointment_id UUID REFERENCES appointments(id);

CREATE UNIQUE INDEX uq_prescriptions_appointment_id
    ON prescriptions (appointment_id)
    WHERE appointment_id IS NOT NULL;
