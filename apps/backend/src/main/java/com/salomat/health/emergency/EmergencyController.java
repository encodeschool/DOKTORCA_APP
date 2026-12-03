package com.salomat.health.emergency;

import com.salomat.health.emergency.EmergencyService.*;
import java.security.Principal;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/health-id")
public class EmergencyController {
    private final EmergencyService service;

    public EmergencyController(EmergencyService service) { this.service = service; }

    @GetMapping
    public HealthId mine(Principal me) { return service.mine(me.getName()); }

    @PutMapping
    public HealthId update(Principal me, @RequestBody UpdateRequest req) { return service.update(me.getName(), req); }

    @GetMapping("/scan/{token}")
    @PreAuthorize("hasAnyRole('DOCTOR','NURSE','ADMIN','SUPER_ADMIN','HOSPITAL_ADMIN','CLINIC_ADMIN')")
    public HealthId scan(Principal me, @PathVariable String token) { return service.scan(me.getName(), token); }
}
