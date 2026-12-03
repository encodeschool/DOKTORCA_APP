package com.salomat.health.notification;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.family.FamilyMember;
import com.salomat.health.family.FamilyMemberRepository;
import com.salomat.health.health.VaccinationRepository;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Background job: appointment reminders (24h before) and vaccination reminders (7 days before). */
@Component
public class ReminderJob {
    private final AppointmentRepository appointments;
    private final VaccinationRepository vaccinations;
    private final FamilyMemberRepository members;
    private final NotificationService notifications;

    public ReminderJob(AppointmentRepository appointments, VaccinationRepository vaccinations,
                       FamilyMemberRepository members, NotificationService notifications) {
        this.appointments = appointments;
        this.vaccinations = vaccinations;
        this.members = members;
        this.notifications = notifications;
    }

    @Scheduled(fixedDelayString = "PT5M")
    @Transactional
    public void run() {
        Instant now = Instant.now();
        appointments.findByStatusAndReminderSentFalseAndStartsAtBetween(AppointmentStatus.CONFIRMED, now, now.plus(Duration.ofHours(24)))
                .forEach(a -> {
                    notifications.send(a.getPatient().getId(), "REMINDER", "Appointment reminder",
                            a.getDoctor().getFullName()
                                    + (a.getFamilyMember() != null
                                    && a.getFamilyMember().getRelation() != FamilyMember.Relation.SELF
                                    ? " for " + a.getFamilyMember().getFullName() : "")
                                    + " · " + a.getStartsAt());
                    a.setReminderSent(true);
                });
        vaccinations.findByReminderSentFalseAndNextDoseOnLessThanEqual(LocalDate.now().plusDays(7)).forEach(v -> {
            members.findById(v.getMemberId()).ifPresent(m ->
                    notifications.send(m.getOwnerId(), "VACCINATION", "Vaccination due",
                            m.getFullName() + ": " + v.getVaccine() + " on " + v.getNextDoseOn()));
            v.setReminderSent(true);
        });
    }
}
