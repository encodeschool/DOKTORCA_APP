package com.salomat.health.timeline;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

/** One entry in a person's health history: visit, prescription, vaccination, document, lab... */
@Getter
@Setter
@Entity
@Table(name = "timeline_events")
public class TimelineEvent {
    @Id private UUID id = UUID.randomUUID();
    @Column(name = "owner_id") private UUID ownerId;
    @Column(name = "member_id") private UUID memberId;
    private String type;
    private String title;
    private String details;
    @Column(name = "occurred_at") private Instant occurredAt;
}
