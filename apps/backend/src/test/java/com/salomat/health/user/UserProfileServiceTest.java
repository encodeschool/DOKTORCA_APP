package com.salomat.health.user;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.Doctor;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.family.FamilyMemberRepository;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

class UserProfileServiceTest {
    @Test
    void updatesUserAndRelatedSelfProfilesWithTrimmedName() {
        Users users = mock(Users.class);
        DoctorRepository doctors = mock(DoctorRepository.class);
        FamilyMemberRepository familyMembers = mock(FamilyMemberRepository.class);
        UserProfileService service = new UserProfileService(users, doctors, familyMembers, mock(PasswordEncoder.class));
        User user = new User();
        UUID userId = UUID.randomUUID();
        user.setId(userId);
        user.setEmail("doctor@example.com");
        user.setFullName("Old Name");
        Doctor doctor = new Doctor();
        doctor.setUserId(userId);
        doctor.setFullName("Old Name");
        FamilyMember self = new FamilyMember();
        self.setOwnerId(userId);
        self.setRelation(FamilyMember.Relation.SELF);
        self.setFullName("Old Name");
        when(users.require("doctor@example.com")).thenReturn(user);
        when(doctors.findByUserId(userId)).thenReturn(Optional.of(doctor));
        when(familyMembers.findFirstByOwnerIdAndRelation(userId, FamilyMember.Relation.SELF))
                .thenReturn(Optional.of(self));

        User updated = service.updateFullName("doctor@example.com", "  New Name  ");

        assertEquals("New Name", updated.getFullName());
        assertEquals("New Name", doctor.getFullName());
        assertEquals("New Name", self.getFullName());
        verify(doctors).findByUserId(userId);
        verify(familyMembers).findFirstByOwnerIdAndRelation(userId, FamilyMember.Relation.SELF);
    }

    @Test
    void changesPasswordOnlyAfterVerifyingCurrentPassword() {
        Users users = mock(Users.class);
        PasswordEncoder encoder = mock(PasswordEncoder.class);
        UserProfileService service = new UserProfileService(
                users, mock(DoctorRepository.class), mock(FamilyMemberRepository.class), encoder);
        User user = new User();
        user.setPasswordHash("old-hash");
        when(users.require("patient@example.com")).thenReturn(user);
        when(encoder.matches("CurrentPass1", "old-hash")).thenReturn(true);
        when(encoder.matches("NewPassword1", "old-hash")).thenReturn(false);
        when(encoder.encode("NewPassword1")).thenReturn("new-hash");

        service.changePassword("patient@example.com", "CurrentPass1", "NewPassword1");

        assertEquals("new-hash", user.getPasswordHash());
        verify(encoder).encode("NewPassword1");
    }

    @Test
    void rejectsIncorrectCurrentPasswordWithoutReplacingHash() {
        Users users = mock(Users.class);
        PasswordEncoder encoder = mock(PasswordEncoder.class);
        UserProfileService service = new UserProfileService(
                users, mock(DoctorRepository.class), mock(FamilyMemberRepository.class), encoder);
        User user = new User();
        user.setPasswordHash("old-hash");
        when(users.require("patient@example.com")).thenReturn(user);
        when(encoder.matches("WrongPassword", "old-hash")).thenReturn(false);

        BusinessException error = assertThrows(BusinessException.class,
                () -> service.changePassword("patient@example.com", "WrongPassword", "NewPassword1"));

        assertEquals("CURRENT_PASSWORD_INVALID", error.getCode());
        assertEquals("old-hash", user.getPasswordHash());
        verify(encoder, never()).encode(anyString());
    }

    @Test
    void rejectsReusingTheCurrentPassword() {
        Users users = mock(Users.class);
        PasswordEncoder encoder = mock(PasswordEncoder.class);
        UserProfileService service = new UserProfileService(
                users, mock(DoctorRepository.class), mock(FamilyMemberRepository.class), encoder);
        User user = new User();
        user.setPasswordHash("old-hash");
        when(users.require("patient@example.com")).thenReturn(user);
        when(encoder.matches("SamePassword1", "old-hash")).thenReturn(true);

        BusinessException error = assertThrows(BusinessException.class,
                () -> service.changePassword("patient@example.com", "SamePassword1", "SamePassword1"));

        assertEquals("PASSWORD_UNCHANGED", error.getCode());
        assertEquals("old-hash", user.getPasswordHash());
        verify(encoder, never()).encode(anyString());
    }
}
