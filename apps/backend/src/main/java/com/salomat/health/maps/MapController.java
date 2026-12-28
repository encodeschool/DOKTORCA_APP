package com.salomat.health.maps;

import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.maps.MapProvider.*;
import com.salomat.health.place.PlaceRepository;
import com.salomat.health.user.UserRepository;
import java.util.List;
import org.springframework.web.bind.annotation.*;

/** Map helpers and public aggregate totals for the health network. */
@RestController
@RequestMapping("/api/v1/maps")
public class MapController {
    private final MapProvider provider;
    private final PlaceRepository places;
    private final DoctorRepository doctors;
    private final UserRepository users;

    public MapController(MapProvider provider, PlaceRepository places,
                         DoctorRepository doctors, UserRepository users) {
        this.provider = provider;
        this.places = places;
        this.doctors = doctors;
        this.users = users;
    }

    @GetMapping("/summary")
    public MapSummary summary() {
        return new MapSummary(
                places.countByType("PHARMACY"),
                places.countByType("LABORATORY"),
                places.countByType("CLINIC"),
                places.countByType("HOSPITAL"),
                doctors.count(),
                users.count());
    }

    /** "Search by city" when location permission is denied. */
    @GetMapping("/geocode")
    public List<GeoResult> geocode(@RequestParam String q) { return provider.geocode(q); }

    @GetMapping("/reverse")
    public GeoResult reverse(@RequestParam double latitude, @RequestParam double longitude) {
        return provider.reverse(latitude, longitude);
    }

    /** Live OpenStreetMap search, e.g. pharmacies within 2 km. */
    @GetMapping("/discover")
    public List<PlaceHit> discover(@RequestParam double latitude, @RequestParam double longitude,
                                   @RequestParam String type, @RequestParam(defaultValue = "2000") int radius) {
        return provider.discover(latitude, longitude, radius, type);
    }
}
