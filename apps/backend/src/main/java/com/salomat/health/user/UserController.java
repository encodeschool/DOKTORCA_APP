package com.salomat.health.user;

import java.security.Principal;
import java.util.UUID;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/users")
public class UserController {
    public record Me(UUID id, String email, String fullName, String phoneNumber, Role role) {}
    public record UpdateMe(@NotBlank @Size(max = 150) String fullName) {}
    public record ChangePassword(
            @NotBlank @Size(max = 72) String currentPassword,
            @NotBlank @Size(min = 8, max = 72) String newPassword) {}

    private final Users users;
    private final UserProfileService profileService;

    public UserController(Users users, UserProfileService profileService) {
        this.users = users;
        this.profileService = profileService;
    }

    @GetMapping("/me")
    public Me me(Principal principal) {
        return toMe(users.require(principal.getName()));
    }

    @PutMapping("/me")
    public Me updateMe(Principal principal, @Valid @RequestBody UpdateMe request) {
        return toMe(profileService.updateFullName(principal.getName(), request.fullName()));
    }

    @PutMapping("/me/password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void changePassword(Principal principal, @Valid @RequestBody ChangePassword request) {
        profileService.changePassword(principal.getName(), request.currentPassword(), request.newPassword());
    }

    private Me toMe(User user) {
        return new Me(user.getId(), user.getEmail(), user.getFullName(), user.getPhoneNumber(), user.getRole());
    }
}
