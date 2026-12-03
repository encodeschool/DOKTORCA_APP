package com.salomat.health.appointment;

import com.salomat.health.appointment.AppointmentDtos.*;
import jakarta.validation.Valid;
import java.security.Principal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class AppointmentController {
    private final AppointmentService service;

    public AppointmentController(AppointmentService service) { this.service = service; }

    /** Public: free slots for a doctor on a day. */
    @GetMapping("/doctors/{doctorId}/slots")
    public List<Instant> slots(@PathVariable Long doctorId,
                               @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return service.slots(doctorId, date);
    }

    @PostMapping("/appointments")
    @ResponseStatus(HttpStatus.CREATED)
    public AppointmentResponse book(Principal me, @Valid @RequestBody CreateAppointmentRequest req) {
        return service.book(me.getName(), req);
    }

    @GetMapping("/appointments/mine")
    public List<AppointmentResponse> mine(Principal me) { return service.mine(me.getName()); }

    @DeleteMapping("/appointments/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cancel(Principal me, @PathVariable UUID id) { service.cancel(me.getName(), id); }

    @PostMapping("/appointments/{id}/start-review")
    @PreAuthorize("hasRole('DOCTOR')")
    public AppointmentResponse startReview(Principal me, @PathVariable UUID id) {
        return service.startReview(me.getName(), id);
    }

    @PostMapping("/appointments/{id}/complete")
    @PreAuthorize("hasRole('DOCTOR')")
    public AppointmentResponse complete(Principal me, @PathVariable UUID id,
                                        @Valid @RequestBody VisitSummaryRequest request) {
        return service.complete(me.getName(), id, request);
    }

    @GetMapping("/doctor/appointments")
    @PreAuthorize("hasRole('DOCTOR')")
    public List<AppointmentResponse> forDoctor(Principal me) { return service.forDoctor(me.getName()); }
}
