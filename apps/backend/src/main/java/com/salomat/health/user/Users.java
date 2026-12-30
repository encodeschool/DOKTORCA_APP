package com.salomat.health.user;

import com.salomat.health.common.BusinessException;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Small helper so services can turn the logged-in email into a User in one line. */
@Component
public class Users {
    private final UserRepository repository;

    public Users(UserRepository repository) { this.repository = repository; }

    public User require(String email) {
        return repository.findByEmailIgnoreCase(email).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "User not found"));
    }

    public User require(UUID id) {
        return repository.findById(id).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "User not found"));
    }

    public List<User> findAllByRoleIn(Collection<Role> roles) {
        return repository.findAllByRoleIn(roles);
    }
}
