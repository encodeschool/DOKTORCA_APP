package com.salomat.health.place;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

/** Clinic, hospital, laboratory or pharmacy shown on the map. */
@Getter
@Setter
@Entity
@Table(name = "places")
public class Place {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    private String type;
    private String name;
    private String address;
    private String city;
    private String phone;
    @Column(name = "opening_hours") private String openingHours;
    private String website;
    private String email;
    private String source;
    @Column(name = "source_id") private String sourceId;
    private double latitude;
    private double longitude;
}
