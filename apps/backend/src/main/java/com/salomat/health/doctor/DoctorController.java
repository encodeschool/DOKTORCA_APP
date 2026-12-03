package com.salomat.health.doctor;

import java.util.List;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/doctors")
public class DoctorController {
    private final DoctorService service;

    public DoctorController(DoctorService service) { this.service = service; }

    @GetMapping("/specializations")
    public List<String> specializations() {
        return service.specializations();
    }

    /** GET /api/v1/doctors/nearby?latitude=41.31&longitude=69.24&radius=5&specialization=Pediatrics */
    @GetMapping("/nearby")
    public List<NearbyDoctor> nearby(@RequestParam double latitude,
                                     @RequestParam double longitude,
                                     @RequestParam(defaultValue = "5") double radius,
                                     @RequestParam(required = false) String specialization) {
        return service.nearby(latitude, longitude, radius, specialization);
    }

    @GetMapping("/{id}")
    public Doctor get(@PathVariable Long id) { return service.get(id); }
}
