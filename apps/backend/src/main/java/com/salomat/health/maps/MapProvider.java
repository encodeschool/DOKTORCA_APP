package com.salomat.health.maps;

import java.util.List;

/**
 * Everything the platform needs from a map service. OsmMapProvider (OpenStreetMap) is the
 * default; to use Google Maps or Mapbox, add another implementation and set MAP_PROVIDER.
 */
public interface MapProvider {
    record GeoResult(String displayName, double latitude, double longitude) {}

    record PlaceHit(String name, String type, String address, String phone, String openingHours,
                    double latitude, double longitude, double distanceKm) {}

    /** Address or city text to coordinates (OSM Nominatim). */
    List<GeoResult> geocode(String query);

    /** Coordinates to address. */
    GeoResult reverse(double latitude, double longitude);

    /** Live search of clinics, hospitals, laboratories or pharmacies around a point (OSM Overpass). */
    List<PlaceHit> discover(double latitude, double longitude, int radiusMeters, String type);
}
