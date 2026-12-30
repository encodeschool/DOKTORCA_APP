package com.salomat.health.appointment;

import com.salomat.health.user.User;
import com.salomat.health.family.FamilyMember;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AppointmentRepository extends JpaRepository<Appointment, UUID> {
    List<Appointment> findByPatientEmailIgnoreCaseOrderByStartsAtDesc(String email);
    List<Appointment> findByDoctorUserIdOrderByStartsAtDesc(UUID doctorUserId);
    List<Appointment> findByDoctorIdAndStartsAtBetweenAndStatusNot(
            Long doctorId, Instant from, Instant to, AppointmentStatus excludedStatus);
    List<Appointment> findByStatusAndReminderSentFalseAndStartsAtBetween(AppointmentStatus status, Instant from, Instant to);
    boolean existsByDoctorIdAndStartsAtAndStatus(Long doctorId, Instant startsAt, AppointmentStatus status);
    boolean existsByPatientIdAndDoctorUserId(UUID patientId, UUID doctorUserId);
    Optional<Appointment> findFirstByPatientIdAndStatusAndStartsAtAfterOrderByStartsAt(UUID patientId, AppointmentStatus status, Instant after);
    Optional<Appointment> findFirstByPatientIdAndStatusOrderByStartsAtDesc(UUID patientId, AppointmentStatus status);
    @Query("""
        select a from Appointment a
        left join a.familyMember fm
        where a.patient.id = :patientId
          and (fm is null or fm.relation = :selfRelation)
          and a.doctor.userId is not null
          and a.status = :status
        order by a.startsAt desc
        """)
    Optional<Appointment> findFirstSelfVisitByPatientIdAndStatus(
            @Param("patientId") UUID patientId,
            @Param("selfRelation") FamilyMember.Relation selfRelation,
            @Param("status") AppointmentStatus status);

    @Query("select distinct a.patient from Appointment a where a.doctor.userId = :doctorUserId")
    List<User> findPatientsOfDoctor(@Param("doctorUserId") UUID doctorUserId);
}
