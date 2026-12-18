package com.truereport.shared.ratelimit;

import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M6-06: RATE_LIMIT_STORE selection - memory is the default, jdbc opts into
 * the shared table, anything else fails fast instead of silently degrading.
 */
class RateLimitStoreConfigTest {

    private final RateLimitStoreConfig config = new RateLimitStoreConfig();
    private final Clock clock = Clock.fixed(Instant.parse("2026-12-18T10:00:00Z"), ZoneOffset.UTC);

    @Test
    void memoryIsTheDefault() {
        assertInstanceOf(InMemoryRateLimitStore.class,
                config.rateLimitStore(clock, null, "memory"));
    }

    @Test
    void jdbcSelectsTheSharedStore() {
        assertInstanceOf(JdbcRateLimitStore.class,
                config.rateLimitStore(clock, new JdbcTemplate(), "jdbc"));
    }

    @Test
    void selectionIsCaseInsensitive() {
        assertInstanceOf(JdbcRateLimitStore.class,
                config.rateLimitStore(clock, new JdbcTemplate(), "JDBC"));
        assertInstanceOf(InMemoryRateLimitStore.class,
                config.rateLimitStore(clock, null, "Memory"));
    }

    @Test
    void unknownStoreFailsFast() {
        assertThrows(IllegalStateException.class,
                () -> config.rateLimitStore(clock, null, "redis"));
    }
}
