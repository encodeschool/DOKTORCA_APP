package com.salomat.health.doctor;

import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.audit.AuditService;
import com.salomat.health.consent.ConsentService;
import com.salomat.health.timeline.TimelineEvent;
import com.salomat.health.timeline.TimelineService;
import com.salomat.health.user.Users;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Endpoints for the logged-in doctor: their patients and (with consent) a patient's timeline. */
@RestController
@RequestMapping("/api/v1/doctor")
@PreAuthorize("hasRole('DOCTOR')")
public class DoctorPortalController {
    public record PatientSummary(UUID id, String fullName, String email) {}

    private final AppointmentRepository appointments;
    private final ConsentService consents;
    private final TimelineService timeline;
    private final AuditService audit;
    private final Users users;

    public DoctorPortalController(AppointmentRepository appointments, ConsentService consents,
                                  TimelineService timeline, AuditService audit, Users users) {
        this.appointments = appointments;
        this.consents = consents;
        this.timeline = timeline;
        this.audit = audit;
        this.users = users;
    }

    @GetMapping("/patients")
    @Transactional(readOnly = true)
    public List<PatientSummary> patients(Principal me) {
        return appointments.findPatientsOfDoctor(users.require(me.getName()).getId()).stream()
                .map(u -> new PatientSummary(u.getId(), u.getFullName(), u.getEmail())).toList();
    }

    @GetMapping("/patients/{patientId}/timeline")
    @Transactional
    public List<TimelineEvent> patientTimeline(Principal me, @PathVariable UUID patientId) {
        consents.assertAccess(me.getName(), patientId, "TIMELINE");
        audit.record(users.require(me.getName()), "VIEW_TIMELINE", patientId, "timeline");
        return timeline.list(patientId, null, 0);
    }
}
