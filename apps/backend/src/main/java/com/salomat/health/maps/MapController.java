package com.salomat.health.maps;

import com.salomat.health.maps.MapProvider.*;
import java.util.List;
import org.springframework.web.bind.annotation.*;

/** Map helpers for the apps. Needs a logged-in user so the public OSM servers cannot be abused through us. */
@RestController
@RequestMapping("/api/v1/maps")
public class MapController {
    private final MapProvider provider;

    public MapController(MapProvider provider) { this.provider = provider; }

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
