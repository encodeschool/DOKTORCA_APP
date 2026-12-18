package com.salomat.health.family;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FamilyMemberRepository extends JpaRepository<FamilyMember, UUID> {
    List<FamilyMember> findByOwnerIdOrderByCreatedAt(UUID ownerId);
    Optional<FamilyMember> findFirstByOwnerIdAndRelation(UUID ownerId, FamilyMember.Relation relation);
}
