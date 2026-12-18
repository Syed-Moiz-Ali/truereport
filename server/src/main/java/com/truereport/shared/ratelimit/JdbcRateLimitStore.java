package com.truereport.shared.ratelimit;

import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.JdbcTemplate;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicLong;

/**
 * M6-06: the shared store for a multi-instance deployment - every instance
 * counts into the same {@code rate_limit_buckets} row (V186), selected with
 * {@code RATE_LIMIT_STORE=jdbc}. NOT enabled by default.
 *
 * <p>Both operations are one atomic fixed-window counter: the window is
 * aligned to the epoch, and a single {@code INSERT ... ON DUPLICATE KEY
 * UPDATE} increments it under MySQL's row lock. The post-increment value is
 * read back through {@code LAST_INSERT_ID(expr)} on the same connection, so
 * concurrent instances each see their own count and exactly {@code limit}
 * callers pass per window. This is the standard fixed-window approximation of
 * the in-memory algorithms (a burst can straddle a window boundary); limits
 * and error responses are unchanged. Expired rows are deleted
 * opportunistically, bounded, every {@value #CLEANUP_EVERY} calls.
 */
public final class JdbcRateLimitStore implements RateLimitStore {

    static final int CLEANUP_EVERY = 256;
    private static final int CLEANUP_BATCH = 1000;

    /**
     * The counter assignment runs first, so {@code window_start} is still the
     * stored value when the IF reads it: same window increments, a new window
     * restarts at 1. {@code LAST_INSERT_ID(expr)} returns the assigned count
     * to this session, which is what makes the decision atomic.
     */
    private static final String UPSERT = """
            INSERT INTO rate_limit_buckets (bucket_key, window_start, counter, expires_at)
            VALUES (?, ?, 1, ?) AS new
            ON DUPLICATE KEY UPDATE
                counter = LAST_INSERT_ID(IF(rate_limit_buckets.window_start = new.window_start,
                        rate_limit_buckets.counter + 1, 1)),
                window_start = new.window_start,
                expires_at = new.expires_at
            """;

    private final JdbcTemplate jdbc;
    private final Clock clock;
    private final AtomicLong calls = new AtomicLong();

    public JdbcRateLimitStore(JdbcTemplate jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Override
    public Decision hit(String key, Duration window, int limit) {
        return consume(key, window, limit);
    }

    @Override
    public Decision acquire(String key, int permits, Duration window) {
        return consume(key, window, Math.max(1, permits));
    }

    private Decision consume(String key, Duration window, int limit) {
        Instant now = clock.instant();
        long windowMillis = Math.max(1, window.toMillis());
        long epochMillis = now.toEpochMilli();
        Instant windowStart = Instant.ofEpochMilli(
                epochMillis - Math.floorMod(epochMillis, windowMillis));
        Instant expiresAt = windowStart.plusMillis(windowMillis);

        Long counter = jdbc.execute((ConnectionCallback<Long>) connection ->
                upsert(connection, key, windowStart, expiresAt));
        long used = counter == null ? 1 : counter;
        cleanupOpportunistically(now);

        boolean allowed = used <= limit;
        long remaining = Math.max(0, limit - used);
        long retryAfterSeconds = allowed ? 0
                : Math.max(1, (expiresAt.toEpochMilli() - epochMillis + 999) / 1000);
        return new Decision(allowed, remaining, retryAfterSeconds);
    }

    /**
     * One statement on one connection: the affected-row count tells an insert
     * (1) from an update (2, the counter always changes), and the update path
     * reads this statement's count back from the session's LAST_INSERT_ID.
     */
    private long upsert(Connection connection, String key, Instant windowStart,
                        Instant expiresAt) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(UPSERT)) {
            statement.setString(1, key);
            statement.setObject(2, LocalDateTime.ofInstant(windowStart, ZoneOffset.UTC));
            statement.setObject(3, LocalDateTime.ofInstant(expiresAt, ZoneOffset.UTC));
            if (statement.executeUpdate() == 1) {
                return 1;
            }
        }
        try (PreparedStatement read = connection.prepareStatement("SELECT LAST_INSERT_ID()");
             ResultSet rows = read.executeQuery()) {
            return rows.next() ? rows.getLong(1) : 1;
        }
    }

    /** Deletes expired rows; package-private so tests can pin it. */
    int cleanupExpired(Instant now) {
        return jdbc.update("DELETE FROM rate_limit_buckets WHERE expires_at < ? LIMIT "
                        + CLEANUP_BATCH,
                LocalDateTime.ofInstant(now, ZoneOffset.UTC));
    }

    private void cleanupOpportunistically(Instant now) {
        if (calls.incrementAndGet() % CLEANUP_EVERY == 0) {
            cleanupExpired(now);
        }
    }
}
