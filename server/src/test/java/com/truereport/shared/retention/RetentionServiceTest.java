package com.truereport.shared.retention;

import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.*;

class RetentionServiceTest {
    @Test
    void disabledRetentionNeverTouchesRecordsEvenWhenPeriodsAreConfigured() {
        var jdbc = mock(JdbcTemplate.class);
        new RetentionService(jdbc, false, 30, 30, 30, true).run();
        verifyNoInteractions(jdbc);
    }

    @Test
    void negativePeriodsAreRejectedRatherThanBecomingAnUnexpectedCutoff() {
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), true, -1, 0, 0, false));
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), true, 0, -1, 0, false));
        assertThrows(IllegalArgumentException.class,
                () -> new RetentionService(mock(JdbcTemplate.class), true, 0, 0, -1, true));
    }
}
