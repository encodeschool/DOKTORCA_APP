package com.salomat.health.health;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "vaccinations")
public class Vaccination {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "member_id") private UUID memberId;
    private String vaccine;
    @Column(name = "given_on") private LocalDate givenOn;
    private String clinic;
    private String doctor;
    @Column(name = "next_dose_on") private LocalDate nextDoseOn;
    @Column(name = "reminder_sent") private boolean reminderSent;
}
