package com.salomat.health.notification;

import com.salomat.health.user.Users;
import java.security.Principal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/notifications")
public class NotificationController {
    private final NotificationRepository repository;
    private final Users users;

    public NotificationController(NotificationRepository repository, Users users) {
        this.repository = repository;
        this.users = users;
    }

    @GetMapping
    public List<Notification> list(Principal me) {
        return repository.findTop50ByUserIdOrderByCreatedAtDesc(users.require(me.getName()).getId());
    }

    @GetMapping("/unread-count")
    public Map<String, Long> unread(Principal me) {
        return Map.of("count", repository.countByUserIdAndReadFalse(users.require(me.getName()).getId()));
    }

    @PostMapping("/{id}/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void markRead(Principal me, @PathVariable UUID id) {
        UUID userId = users.require(me.getName()).getId();
        repository.findById(id).filter(n -> n.getUserId().equals(userId)).ifPresent(n -> n.setRead(true));
    }
}
