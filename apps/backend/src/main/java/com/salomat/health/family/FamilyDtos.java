package com.salomat.health.family;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;

public final class FamilyDtos {
    private FamilyDtos() {}

    public record MemberRequest(@NotBlank String fullName, @NotNull FamilyMember.Relation relation,
                                LocalDate birthDate, String gender, String bloodGroup, String allergies) {}
}
