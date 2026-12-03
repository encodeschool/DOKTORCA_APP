package com.salomat.health.family;

import jakarta.persistence.*;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

/** One person in a family. Every member has an independent health profile. */
@Getter
@Setter
@Entity
@Table(name = "family_members")
public class FamilyMember {
    public enum Relation { SELF, SPOUSE, CHILD, PARENT, OTHER }

    @Id private UUID id = UUID.randomUUID();
    @Column(name = "owner_id") private UUID ownerId;
    @Column(name = "full_name") private String fullName;
    @Enumerated(EnumType.STRING) private Relation relation;
    @Column(name = "birth_date") private LocalDate birthDate;
    private String gender;
    @Column(name = "blood_group") private String bloodGroup;
    private String allergies;
    @Column(name = "created_at") private Instant createdAt = Instant.now();
}
