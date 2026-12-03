package com.salomat.health.review;

import com.salomat.health.appointment.Appointment;
import com.salomat.health.appointment.AppointmentRepository;
import com.salomat.health.appointment.AppointmentStatus;
import com.salomat.health.common.BusinessException;
import com.salomat.health.doctor.DoctorRepository;
import com.salomat.health.user.Users;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ReviewService {
    public record CreateRequest(UUID appointmentId, int rating, String comment) {}

    private final ReviewRepository reviews;
    private final AppointmentRepository appointments;
    private final DoctorRepository doctors;
    private final Users users;

    public ReviewService(ReviewRepository reviews, AppointmentRepository appointments, DoctorRepository doctors, Users users) {
        this.reviews = reviews;
        this.appointments = appointments;
        this.doctors = doctors;
        this.users = users;
    }

    /** Only the patient of a COMPLETED appointment can review, once per appointment (verified reviews). */
    @Transactional
    public Review create(String email, CreateRequest req) {
        var patient = users.require(email);
        Appointment a = appointments.findById(req.appointmentId())
                .filter(x -> x.getPatient().getId().equals(patient.getId()))
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND, "APPOINTMENT_NOT_FOUND", "Appointment not found"));
        if (a.getStatus() != AppointmentStatus.COMPLETED) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "NOT_COMPLETED", "You can review after the visit is completed");
        }
        if (req.rating() < 1 || req.rating() > 5) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Rating must be 1 to 5");
        }
        if (reviews.existsByAppointmentId(a.getId())) {
            throw new BusinessException(HttpStatus.CONFLICT, "ALREADY_REVIEWED", "This visit was already reviewed");
        }
        var r = new Review();
        r.setAppointmentId(a.getId());
        r.setPatientId(patient.getId());
        r.setDoctorId(a.getDoctor().getId());
        r.setRating(req.rating());
        r.setComment(req.comment());
        reviews.save(r);
        var doctor = a.getDoctor();
        doctor.setRating(BigDecimal.valueOf(reviews.averageRating(doctor.getId())).setScale(1, RoundingMode.HALF_UP));
        doctor.setReviewsCount((int) reviews.countByDoctorId(doctor.getId()));
        return r;
    }

    public java.util.List<Review> forDoctor(Long doctorId) { return reviews.findTop50ByDoctorIdOrderByCreatedAtDesc(doctorId); }
}
