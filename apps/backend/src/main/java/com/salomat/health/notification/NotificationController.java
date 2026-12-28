package com.salomat.health.notification;

import com.salomat.health.user.Users;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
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
    public record DeviceRequest(@NotBlank @Size(max = 4096) String token,
                                @NotBlank @Size(max = 20) String platform) {}

    private final NotificationRepository repository;
    private final PushDeviceRepository devices;
    private final FirebasePushService push;
    private final Users users;

    public NotificationController(NotificationRepository repository, PushDeviceRepository devices,
                                  FirebasePushService push, Users users) {
        this.repository = repository;
        this.devices = devices;
        this.push = push;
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

    @GetMapping("/push-status")
    public Map<String, Boolean> pushStatus() {
        return Map.of("configured", push.isConfigured());
    }

    @PostMapping("/{id}/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void markRead(Principal me, @PathVariable UUID id) {
        UUID userId = users.require(me.getName()).getId();
        repository.findById(id).filter(n -> n.getUserId().equals(userId)).ifPresent(n -> n.setRead(true));
    }

    @PostMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void registerDevice(Principal me, @Valid @RequestBody DeviceRequest request) {
        String platform = request.platform().toUpperCase(java.util.Locale.ROOT);
        if (!List.of("WEB", "ANDROID", "IOS").contains(platform)) {
            throw new com.salomat.health.common.BusinessException(
                    HttpStatus.BAD_REQUEST, "INVALID_PLATFORM", "Platform must be WEB, ANDROID or IOS");
        }
        UUID userId = users.require(me.getName()).getId();
        PushDevice device = devices.findByToken(request.token()).orElseGet(PushDevice::new);
        device.setUserId(userId);
        device.setToken(request.token());
        device.setPlatform(platform);
        devices.save(device);
    }

    @DeleteMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void removeDevice(Principal me, @Valid @RequestBody DeviceRequest request) {
        UUID userId = users.require(me.getName()).getId();
        devices.findByToken(request.token())
                .filter(device -> device.getUserId().equals(userId))
                .ifPresent(devices::delete);
    }
}
