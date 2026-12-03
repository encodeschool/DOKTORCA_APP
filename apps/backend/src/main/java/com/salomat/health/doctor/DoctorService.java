package com.salomat.health.doctor;

import com.salomat.health.common.BusinessException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class DoctorService {
    private static final int MAX_RESULTS = 50;
    private final DoctorRepository repository;

    public DoctorService(DoctorRepository repository) { this.repository = repository; }

    public List<String> specializations() {
        return repository.findDistinctSpecializations();
    }

    public List<NearbyDoctor> nearby(double lat, double lon, double radiusKm, String specialization) {
        if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_COORDINATES", "Invalid coordinates");
        }
        String spec = (specialization == null || specialization.isBlank()) ? null : specialization;
        return repository.findNearby(lat, lon, radiusKm * 1000, spec, MAX_RESULTS);
    }

    public Doctor get(Long id) {
        return repository.findById(id).orElseThrow(() ->
                new BusinessException(HttpStatus.NOT_FOUND, "DOCTOR_NOT_FOUND", "Doctor not found"));
    }
}
