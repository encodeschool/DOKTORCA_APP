package com.salomat.health.prescription;

import com.salomat.health.prescription.PrescriptionService.CreateRequest;
import java.security.Principal;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/prescriptions")
public class PrescriptionController {
    private final PrescriptionService service;

    public PrescriptionController(PrescriptionService service) { this.service = service; }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('DOCTOR')")
    public Prescription create(Principal me, @RequestBody CreateRequest req) { return service.create(me.getName(), req); }

    @GetMapping("/mine")
    public List<Prescription> mine(Principal me) { return service.mine(me.getName()); }
}
