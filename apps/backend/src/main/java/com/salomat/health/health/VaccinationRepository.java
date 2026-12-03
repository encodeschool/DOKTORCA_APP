package com.salomat.health.health;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VaccinationRepository extends JpaRepository<Vaccination, UUID> {
    List<Vaccination> findByMemberIdOrderByGivenOnDesc(UUID memberId);
    List<Vaccination> findByReminderSentFalseAndNextDoseOnLessThanEqual(LocalDate date);
}
