package com.salomat.health.family;

import com.salomat.health.family.FamilyDtos.MemberRequest;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/family")
public class FamilyController {
    private final FamilyService service;

    public FamilyController(FamilyService service) { this.service = service; }

    @GetMapping
    public List<FamilyMember> list(Principal me) { return service.list(me.getName()); }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public FamilyMember add(Principal me, @Valid @RequestBody MemberRequest req) { return service.add(me.getName(), req); }

    @PutMapping("/{id}")
    public FamilyMember update(Principal me, @PathVariable UUID id, @Valid @RequestBody MemberRequest req) {
        return service.update(me.getName(), id, req);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(Principal me, @PathVariable UUID id) { service.delete(me.getName(), id); }
}
