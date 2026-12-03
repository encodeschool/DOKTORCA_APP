package com.salomat.health.emergency;

import jakarta.persistence.*;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "emergency_profiles")
public class EmergencyProfile {
    @Id @Column(name = "user_id") private UUID userId;
    @Column(name = "blood_group") private String bloodGroup;
    private String allergies;
    private String medications;
    private String conditions;
    private String contacts;
    @Column(name = "qr_token") private String qrToken;
}
