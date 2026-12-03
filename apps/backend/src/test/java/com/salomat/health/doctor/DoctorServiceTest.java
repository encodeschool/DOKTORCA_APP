package com.salomat.health.doctor;

import static org.junit.jupiter.api.Assertions.assertThrows;

import com.salomat.health.common.BusinessException;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

class DoctorServiceTest {
    private final DoctorService service = new DoctorService(Mockito.mock(DoctorRepository.class));

    @Test
    void rejectsInvalidCoordinates() {
        assertThrows(BusinessException.class, () -> service.nearby(120, 69.2, 5, null));
    }
}
