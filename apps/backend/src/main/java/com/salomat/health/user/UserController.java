package com.salomat.health.user;

import java.security.Principal;
import java.util.UUID;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/users")
public class UserController {
    public record Me(UUID id, String email, String fullName, Role role) {}

    private final Users users;

    public UserController(Users users) { this.users = users; }

    @GetMapping("/me")
    public Me me(Principal principal) {
        User u = users.require(principal.getName());
        return new Me(u.getId(), u.getEmail(), u.getFullName(), u.getRole());
    }
}
