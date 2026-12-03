ALTER TABLE appointments
    ADD COLUMN visit_summary TEXT,
    ADD COLUMN diagnosis VARCHAR(1000),
    ADD COLUMN treatment_plan TEXT,
    ADD COLUMN follow_up VARCHAR(1000);
