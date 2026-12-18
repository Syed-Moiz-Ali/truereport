-- M6-05 (B-G6): per-worker leases so every @Scheduled worker stays claim-safe
-- when a second API instance runs (M6-scale-ops §D/§E/§G.3).
--
-- One row per worker unit ("delivery", "report-generation",
-- "content-translation", "retention", "storage-metrics", "rollover",
-- "dunning", "suspension-sweep", "webhook-dispatch"). The holder is a random
-- instance UUID (one per JVM).
--
-- Acquisition is one conditional UPDATE, so MySQL's row lock makes exactly
-- one instance win:
--   UPDATE worker_leases SET holder_id = ?, acquired_at = ?, expires_at = ?,
--          heartbeat_at = ?, version = version + 1
--   WHERE lease_name = ? AND (expires_at <= ? OR holder_id = ?)
-- (expires_at <= now also covers a released row, which is expired in place at
-- the release instant). A crashed holder's lease is stolen after the TTL;
-- release keeps the row for diagnostics instead of deleting it.
--
-- Rollback: forward-only repo (T5). Additive table with no references; dropping
-- it only loses lease state (the next tick re-creates each row), so code that
-- never reads it is safe to run against a schema without it - but the entity is
-- validated at boot, so a rollback pairs with a code revert. Never edit this
-- file once applied.

CREATE TABLE worker_leases (
    lease_name VARCHAR(100) NOT NULL,
    holder_id VARCHAR(36) NOT NULL,
    acquired_at DATETIME(6) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    heartbeat_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_worker_leases PRIMARY KEY (lease_name),
    INDEX ix_worker_leases_expires (expires_at)
);
