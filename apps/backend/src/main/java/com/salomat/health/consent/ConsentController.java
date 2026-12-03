package com.salomat.health.consent;

import com.salomat.health.consent.ConsentService.GrantRequest;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/consents")
public class ConsentController {
    private final ConsentService service;

    public ConsentController(ConsentService service) { this.service = service; }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Consent grant(Principal me, @RequestBody GrantRequest req) { return service.grant(me.getName(), req); }

    @GetMapping
    public List<Consent> mine(Principal me) { return service.mine(me.getName()); }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void revoke(Principal me, @PathVariable UUID id) { service.revoke(me.getName(), id); }
}
