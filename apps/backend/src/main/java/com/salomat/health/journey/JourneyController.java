package com.salomat.health.journey;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.prescription.PrescriptionRepository;
import com.salomat.health.user.Users;
import java.security.Principal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** "What should I do next?" Builds a simple step list from the user's visits and prescriptions. */
@RestController
@RequestMapping("/api/v1/journey")
public class JourneyController {
    public enum State { DONE, CURRENT, TODO }
    public record Step(String title, String subtitle, State state) {}

    private final AppointmentRepository appointments;
    private final PrescriptionRepository prescriptions;
    private final Users users;

    public JourneyController(AppointmentRepository appointments, PrescriptionRepository prescriptions, Users users) {
        this.appointments = appointments;
        this.prescriptions = prescriptions;
        this.users = users;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<Step> journey(Principal me) {
        var user = users.require(me.getName());
        List<Step> steps = new ArrayList<>();

        var last = appointments.findFirstByPatientIdAndStatusOrderByStartsAtDesc(user.getId(), AppointmentStatus.COMPLETED);
        steps.add(last.map(a -> new Step("Consultation", a.getDoctor().getFullName(), State.DONE))
                .orElse(new Step("Consultation", "Book your first visit", State.CURRENT)));

        var rx = prescriptions.findByPatientIdOrderByIssuedAtDesc(user.getId());
        steps.add(rx.isEmpty() ? new Step("Treatment", "No prescriptions yet", State.TODO)
                : new Step("Treatment", rx.size() + " prescription(s) received", State.DONE));

        var next = appointments.findFirstByPatientIdAndStatusAndStartsAtAfterOrderByStartsAt(
                user.getId(), AppointmentStatus.CONFIRMED, Instant.now());
        steps.add(next.map(a -> new Step("Follow-up appointment", a.getDoctor().getFullName() + " · " + a.getStartsAt(), State.CURRENT))
                .orElse(new Step("Follow-up appointment", "Book a follow-up", last.isPresent() ? State.CURRENT : State.TODO)));

        steps.add(new Step("Preventive checkup", "Once a year", State.TODO));
        return steps;
    }
}
