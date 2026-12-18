package com.truereport.shared.retention;

import com.truereport.shared.leases.WorkerLeaseService;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

class RetentionServiceTest {

    /** The lease is M6-05 plumbing; these tests run as the single instance. */
    private static WorkerLeaseService leases() {
        WorkerLeaseService leases = mock(WorkerLeaseService.class);
        when(leases.tryAcquire(anyString())).thenReturn(true);
        return leases;
    }

    @Test
    void disabledRetentionNeverTouchesRecordsEvenWhenPeriodsAreConfigured() {
        var jdbc = mock(JdbcTemplate.class);
        new RetentionService(jdbc, leases(), false, 30, 30, 30, true).run();
        verifyNoInteractions(jdbc);
    }

    @Test
    void negativePeriodsAreRejectedRatherThanBecomingAnUnexpectedCutoff() {
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), leases(), true, -1, 0, 0, false));
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), leases(), true, 0, -1, 0, false));
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), leases(), true, 0, 0, -1, true));
    }
}
