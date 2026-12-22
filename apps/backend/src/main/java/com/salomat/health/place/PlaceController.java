package com.salomat.health.place;

import java.util.List;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/places")
public class PlaceController {
    private final PlaceRepository repository;

    public PlaceController(PlaceRepository repository) { this.repository = repository; }

    /** GET /api/v1/places/nearby?latitude=..&longitude=..&radius=5&type=PHARMACY (type: CLINIC, HOSPITAL, LABORATORY, PHARMACY) */
    @GetMapping("/nearby")
    public List<NearbyPlace> nearby(@RequestParam double latitude, @RequestParam double longitude,
                                    @RequestParam(defaultValue = "5") double radius,
                                    @RequestParam(required = false) String type,
                                    @RequestParam(defaultValue = "2000") int limit) {
        String t = (type == null || type.isBlank()) ? null : type.toUpperCase();
        int safeLimit = Math.min(Math.max(limit, 1), 2000);
        return repository.findNearby(latitude, longitude, radius * 1000, t, safeLimit);
    }
}
