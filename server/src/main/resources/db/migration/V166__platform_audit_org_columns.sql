-- M2-02 audit unification: scope columns on the single audit writer's
-- table. platform_audit_events ids are VARCHAR(36) (V100 clean baseline),
-- so the new columns match that type. Nullable, forward-only, no
-- backfill: historical rows (and the frozen legacy audit_events archive)
-- keep NULL scope. Rollback: drop the two columns + index (additive only,
-- no data loss beyond the new scope values).
ALTER TABLE platform_audit_events
    ADD COLUMN organisation_id VARCHAR(36) NULL,
    ADD COLUMN workshop_id VARCHAR(36) NULL;

CREATE INDEX ix_platform_audit_org_occurred
    ON platform_audit_events (organisation_id, occurred_at);
