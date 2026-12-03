package com.salomat.health.family;

import com.salomat.health.common.BusinessException;
import com.salomat.health.family.FamilyDtos.MemberRequest;
import com.salomat.health.user.User;
import com.salomat.health.user.Users;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class FamilyService {
    private final FamilyMemberRepository repository;
    private final Users users;

    public FamilyService(FamilyMemberRepository repository, Users users) {
        this.repository = repository;
        this.users = users;
    }

    /** Called at registration so every account has a profile for the account owner. */
    @Transactional
    public FamilyMember createSelf(User user) {
        var self = new FamilyMember();
        self.setOwnerId(user.getId());
        self.setFullName(user.getFullName());
        self.setRelation(FamilyMember.Relation.SELF);
        return repository.save(self);
    }

    @Transactional(readOnly = true)
    public List<FamilyMember> list(String email) {
        return repository.findByOwnerIdOrderByCreatedAt(users.require(email).getId());
    }

    @Transactional
    public FamilyMember add(String email, MemberRequest req) {
        var member = new FamilyMember();
        member.setOwnerId(users.require(email).getId());
        apply(member, req);
        return repository.save(member);
    }

    @Transactional
    public FamilyMember update(String email, UUID id, MemberRequest req) {
        var member = requireOwned(email, id);
        apply(member, req);
        return member;
    }

    @Transactional
    public void delete(String email, UUID id) {
        var member = requireOwned(email, id);
        if (member.getRelation() == FamilyMember.Relation.SELF) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "CANNOT_DELETE_SELF", "You cannot delete your own profile");
        }
        repository.delete(member);
    }

    /** A user may only touch members of their own family. Parents manage children this way. */
    public FamilyMember requireOwned(String email, UUID memberId) {
        UUID ownerId = users.require(email).getId();
        return repository.findById(memberId).filter(m -> m.getOwnerId().equals(ownerId))
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "MEMBER_NOT_FOUND", "Family member not found"));
    }

    private void apply(FamilyMember m, MemberRequest r) {
        m.setFullName(r.fullName());
        m.setRelation(r.relation());
        m.setBirthDate(r.birthDate());
        m.setGender(r.gender());
        m.setBloodGroup(r.bloodGroup());
        m.setAllergies(r.allergies());
    }
}
