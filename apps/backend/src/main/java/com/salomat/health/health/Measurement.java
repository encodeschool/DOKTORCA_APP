package com.salomat.health.health;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "health_measurements")
public class Measurement {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "member_id") private UUID memberId;
    @Enumerated(EnumType.STRING) private MeasurementType type;
    private double value;
    private Double value2;          // diastolic pressure for BLOOD_PRESSURE
    @Column(name = "measured_at") private Instant measuredAt;
    private String source = "MANUAL"; // later: wearable adapters write other sources
}
