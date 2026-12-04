package com.salomat.health.common;

import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyService;
import com.salomat.health.user.Role;
import com.salomat.health.user.User;
import com.salomat.health.user.UserRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * DEVELOPMENT ONLY (profile "dev"). Creates demo accounts so you can log in right away:
 *   admin@salomat.dev, demo@salomat.dev, doctor1@salomat.dev ... doctor5@salomat.dev
 * Password: DEV_SEED_PASSWORD (default Passw0rd!dev). Never enable the dev profile in production.
 */
@Component
@Profile("dev")
public class DevDataSeeder implements CommandLineRunner {
    private final UserRepository users;
    private final DoctorRepository doctors;
    private final FamilyService family;
    private final PasswordEncoder encoder;
    private final String password;

    public DevDataSeeder(UserRepository users, DoctorRepository doctors, FamilyService family,
                         PasswordEncoder encoder, @Value("${DEV_SEED_PASSWORD:Passw0rd!dev}") String password) {
        this.users = users;
        this.doctors = doctors;
        this.family = family;
        this.encoder = encoder;
        this.password = password;
    }

    @Override
    @Transactional
    public void run(String... args) {
        create("admin@salomat.dev", "Platform Admin", Role.ADMIN);
        create("demo@salomat.dev", "Aziza Karimova", Role.PATIENT);
        int n = 1;
        for (var doctor : doctors.findAll()) {
            if (doctor.getUserId() == null) {
                User u = create("doctor" + n + "@salomat.dev", doctor.getFullName(), Role.DOCTOR);
                doctor.setUserId(u.getId());
            }
            n++;
        }
    }

    private User create(String email, String name, Role role) {
        return users.findByEmailIgnoreCase(email).map(existing -> {
            existing.setPasswordHash(encoder.encode(password));
            return users.save(existing);
        }).orElseGet(() -> {
            User u = new User();
            u.setEmail(email);
            u.setFullName(name);
            u.setRole(role);
            u.setPasswordHash(encoder.encode(password));
            users.save(u);
            family.createSelf(u);
            return u;
        });
    }
}
