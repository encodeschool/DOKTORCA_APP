package com.salomat.health.doctor;

import java.math.BigDecimal;

/** Projection filled directly from the PostGIS query. Spring turns it into JSON. */
public interface NearbyDoctor {
    Long getId();
    String getFullName();
    String getSpecialization();
    String getClinicName();
    BigDecimal getRating();
    BigDecimal getConsultationPrice();
    Double getLatitude();
    Double getLongitude();
    Double getDistanceKm();
}
