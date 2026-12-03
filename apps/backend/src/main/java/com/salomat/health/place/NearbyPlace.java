package com.salomat.health.place;

public interface NearbyPlace {
    Long getId();
    String getType();
    String getName();
    String getAddress();
    String getPhone();
    String getOpeningHours();
    Double getLatitude();
    Double getLongitude();
    Double getDistanceKm();
}
