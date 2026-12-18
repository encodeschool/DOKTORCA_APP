package com.salomat.health.user;

import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.family.FamilyMemberRepository;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserProfileService {
    private final Users users;
    private final DoctorRepository doctors;
    private final FamilyMemberRepository familyMembers;
    private final PasswordEncoder passwordEncoder;

    public UserProfileService(Users users, DoctorRepository doctors, FamilyMemberRepository familyMembers,
                              PasswordEncoder passwordEncoder) {
        this.users = users;
        this.doctors = doctors;
        this.familyMembers = familyMembers;
        this.passwordEncoder = passwordEncoder;
    }

    @Transactional
    public User updateFullName(String email, String fullName) {
        User user = users.require(email);
        String updatedName = fullName.trim();
        user.setFullName(updatedName);
        doctors.findByUserId(user.getId()).ifPresent(doctor -> doctor.setFullName(updatedName));
        familyMembers.findFirstByOwnerIdAndRelation(user.getId(), FamilyMember.Relation.SELF)
                .ifPresent(member -> member.setFullName(updatedName));
        return user;
    }

    @Transactional
    public void changePassword(String email, String currentPassword, String newPassword) {
        User user = users.require(email);
        if (!passwordEncoder.matches(currentPassword, user.getPasswordHash())) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "CURRENT_PASSWORD_INVALID",
                    "Current password is incorrect");
        }
        if (passwordEncoder.matches(newPassword, user.getPasswordHash())) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "PASSWORD_UNCHANGED",
                    "Choose a password you have not used for this account");
        }
        user.setPasswordHash(passwordEncoder.encode(newPassword));
    }
}
