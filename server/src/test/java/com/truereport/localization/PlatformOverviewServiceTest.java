package com.truereport.localization;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST S10 defect pin (2026-12-14): recentActivity() selected the
 * ENTIRE platform_audit_events table ordered by occurred_at and truncated
 * to 8 rows in Java. On an accumulated audit table that made every
 * /platform/overview request a full scan+sort (p95 4.2 s at 50 VU on the
 * dev stack). The SQL now carries LIMIT 8; this test pins that the query
 * sent to the database is bounded.
 */
class PlatformOverviewServiceTest {

    @Test
    @SuppressWarnings("unchecked")
    void recentActivityQueryIsBoundedInSql() {
        JdbcTemplate jdbc = Mockito.mock(JdbcTemplate.class);
        LocalizationService localization = Mockito.mock(LocalizationService.class);
        Mockito.when(localization.coverage()).thenThrow(new IllegalStateException("down"));

        Mockito.when(jdbc.queryForList(Mockito.contains("FROM platform_audit_events")))
                .thenReturn(List.of(
                        Map.of("id", "a1", "actor_user_id", "u1", "action_code", "CREATED",
                                "entity_type", "ITEM", "entity_id", "i1",
                                "occurred_at", LocalDateTime.of(2026, 1, 1, 10, 0)),
                        Map.of("id", "a2", "actor_user_id", "u2", "action_code", "UPDATED",
                                "entity_type", "ITEM", "entity_id", "i2",
                                "occurred_at", LocalDateTime.of(2026, 1, 1, 9, 0))));

        var overview = new PlatformOverviewService(jdbc, localization).overview();
        assertEquals(2, overview.recentActivity().size());
        assertEquals("CREATED", overview.recentActivity().get(0).action());

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        // queryForList(String) with no args is the recent-activity call.
        Mockito.verify(jdbc, Mockito.atLeastOnce()).queryForList(sql.capture());
        assertTrue(sql.getAllValues().stream().anyMatch(s -> s.contains("LIMIT 8")),
                "recent-activity SQL must be bounded in the database, not in Java: "
                        + sql.getAllValues());
    }
}
