-- M6-06: shared rate-limit counters so a second API instance counts the same
-- budget (M6-scale-ops §E externalised limits, §O M6-06).
--
-- One row per (limiter key, fixed window). The key already carries its
-- limiter namespace ("auth:login|1.2.3.4", "api-key:<hash>", ...), so a key
-- is only ever touched with one window length. Writes are one atomic
-- INSERT ... ON DUPLICATE KEY UPDATE, so concurrent instances increment the
-- same row under MySQL's row lock; expired rows are deleted opportunistically
-- by the store (index on expires_at).
--
-- This table backs the JDBC store only. RATE_LIMIT_STORE defaults to memory;
-- jdbc exists for a multi-instance deployment and is not enabled by default.
-- Rollback: forward-only repo (T5) - the runtime rollback is flipping
-- RATE_LIMIT_STORE back to memory (the app then ignores this table); dropping
-- it loses counters only (they reset), nothing references it.

CREATE TABLE rate_limit_buckets (
    bucket_key VARCHAR(191) NOT NULL,
    window_start DATETIME(6) NOT NULL,
    counter INT NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_rate_limit_buckets PRIMARY KEY (bucket_key),
    INDEX ix_rate_limit_buckets_expires (expires_at)
);
