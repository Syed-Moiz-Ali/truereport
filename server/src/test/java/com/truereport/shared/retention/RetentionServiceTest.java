package com.truereport.shared.retention;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import java.util.Map;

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

    private static RetentionService service(JdbcTemplate jdbc, boolean enabled,
                                            Map<String, Integer> days) {
        DataRetentionPolicyStore policies = mock(DataRetentionPolicyStore.class);
        when(policies.all()).thenReturn(Map.of());
        return new RetentionService(jdbc, leases(), policies,
                new RetentionProperties(enabled, false, null, days),
                mock(FieldAuditService.class));
    }

    @Test
    void disabledRetentionNeverTouchesRecordsEvenWhenPeriodsAreConfigured() {
        var jdbc = mock(JdbcTemplate.class);
        service(jdbc, false, Map.of("delivery-records", 30)).run();
        verifyNoInteractions(jdbc);
    }

    @Test
    void negativePeriodsAreRejectedRatherThanBecomingAnUnexpectedCutoff() {
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionProperties(true, false, null, Map.of("delivery-records", -1)));
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionProperties(true, false, null, Map.of("public-share-links", -1)));
    }
}
