package com.salomat.health.timeline;

import com.salomat.health.user.Users;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/timeline")
public class TimelineController {
    private final TimelineService service;
    private final Users users;

    public TimelineController(TimelineService service, Users users) {
        this.service = service;
        this.users = users;
    }

    @GetMapping
    public List<TimelineEvent> mine(Principal me, @RequestParam(required = false) UUID memberId,
                                    @RequestParam(defaultValue = "0") int page) {
        return service.list(users.require(me.getName()).getId(), memberId, page);
    }
}
