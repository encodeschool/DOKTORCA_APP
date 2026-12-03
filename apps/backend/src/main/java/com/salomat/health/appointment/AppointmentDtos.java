package com.salomat.health.appointment;

import jakarta.validation.constraints.Future;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import jakarta.validation.Valid;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class AppointmentDtos {
    private AppointmentDtos() {}

    public record CreateAppointmentRequest(@NotNull Long doctorId,
                                           @NotNull @Future Instant startsAt,
                                           @NotNull AppointmentType type,
                                           UUID memberId) {}

    public record VisitSummaryRequest(@NotBlank @Size(max = 4000) String visitSummary,
                                      @Size(max = 1000) String diagnosis,
                                      @Size(max = 4000) String treatmentPlan,
                                      @Size(max = 1000) String followUp,
                                      @Valid PrescriptionRequest prescription) {}

    public record PrescriptionRequest(@Size(max = 1000) String notes,
                                      @Size(max = 20) List<@Valid PrescriptionItemRequest> items) {}

    public record PrescriptionItemRequest(@NotBlank @Size(max = 150) String name,
                                          @Size(max = 60) String dose,
                                          @Size(max = 60) String frequency,
                                          @Size(max = 60) String duration,
                                          @Size(max = 255) String instructions) {}

    public record PrescriptionItemResponse(String name, String dose, String frequency,
                                           String duration, String instructions) {}

    public record PrescriptionSummaryResponse(UUID id, String notes,
                                              List<PrescriptionItemResponse> items,
                                              Instant issuedAt) {}

    public record AppointmentResponse(UUID id, Long doctorId, UUID doctorUserId,
                                      UUID patientId, String patientName, String patientEmail,
                                      String doctorName, String clinicName, Instant startsAt,
                                      AppointmentType type, AppointmentStatus status,
                                      String visitSummary, String diagnosis,
                                      String treatmentPlan, String followUp,
                                      PrescriptionSummaryResponse prescription,
                                      UUID memberId, String memberName, String memberRelation) {}
}
