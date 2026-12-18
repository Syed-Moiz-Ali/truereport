-- M6-09: per-data-class retention registry + organisation data rights
-- (export / delete request) (M6-scale-ops §D/§E/§F/§G.4/§G.5, renumbered to
-- V187: repo max was V186, AGENT-PLAYBOOK §c).
--
-- data_retention_policy documents the retention of every operational data
-- class in one place: the day count the purge worker uses when nothing
-- overrides it, whether the class may ever be purged, and the legal basis
-- placeholder. The legal basis text is a PLACEHOLDER: the actual retention
-- periods and the UAE PDPL posture are an open founder/legal confirmation
-- (Q92) - the seeded numbers are the spec's PROPOSED defaults, not legal
-- advice. purgeable = FALSE (audit events) means the class is archived and
-- never deleted by the purge worker. Env overrides live in
-- truereport.retention.days.<class> (0 disables a class).
--
-- organisations gains the per-org retention settings from §D/§G.4
-- (retention_days, evidence_retention_days, retention_hold = legal hold
-- blocks deletion) plus the soft-delete markers used by the org deletion
-- flow: deletion is a soft delete/anonymisation only - rows and files are
-- never hard-deleted synchronously, and backups age out by rotation
-- (M6-02 residual, disclosed in the terms per the founder checklist).
--
-- org_data_export_jobs is the async export job (QUEUED -> RUNNING ->
-- READY/FAILED/EXPIRED). The bundle is written to object storage under
-- orgs/{oid}/exports/ and expires (default 7 days); org_data_export_links
-- holds single-use, short-lived download tokens (only the SHA-256 hash is
-- stored, the refresh-token pattern).
--
-- org_data_delete_requests is the maker/checker flow: an ORG_OWNER requests,
-- a PLATFORM_OWNER confirms with the org slug typed as the confirm token.
-- CONFIRMED means the org was soft-deleted and its PII anonymised; the audit
-- trail and backups are kept.
--
-- Rollback: forward-only repo (T5). Every change is additive (new nullable
-- columns with defaults, three new tables). Before release the tables can be
-- dropped and the columns removed; runtime rollback of the feature is
-- RETENTION_ENABLED=false (purge off) and simply not calling the data-rights
-- endpoints. After a CONFIRMED delete the anonymisation is intentionally
-- irreversible - restoring the org name/PII would have to come from a backup.
-- Never edit this file once applied.

ALTER TABLE organisations
    ADD COLUMN retention_days INT NULL,
    ADD COLUMN evidence_retention_days INT NULL,
    ADD COLUMN retention_hold BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN deleted_at DATETIME(6) NULL,
    ADD COLUMN deletion_requested_at DATETIME(6) NULL,
    ADD COLUMN anonymised_at DATETIME(6) NULL,
    ADD CONSTRAINT ck_organisations_retention_days
        CHECK (retention_days IS NULL OR retention_days >= 0),
    ADD CONSTRAINT ck_organisations_evidence_retention_days
        CHECK (evidence_retention_days IS NULL OR evidence_retention_days >= 0);

CREATE TABLE data_retention_policy (
    data_class VARCHAR(64) NOT NULL,
    retention_days INT NULL,
    purgeable BOOLEAN NOT NULL,
    legal_basis VARCHAR(255) NOT NULL,
    notes VARCHAR(500) NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_data_retention_policy PRIMARY KEY (data_class),
    CONSTRAINT ck_data_retention_days CHECK (retention_days IS NULL OR retention_days >= 0)
);

INSERT INTO data_retention_policy
    (data_class, retention_days, purgeable, legal_basis, notes, updated_at)
VALUES
    ('public-share-links', 90, TRUE,
     'Data minimisation - customer report access ends when a link is revoked/abandoned (Q92 founder/legal confirm)',
     'Revoked and never-activated links only; ACTIVE links are never purged.', UTC_TIMESTAMP(6)),
    ('report-documents', 365, TRUE,
     'Data minimisation - generated PDF derivatives are reproducible from the snapshot (Q92 founder/legal confirm)',
     'FAILED documents and documents of CANCELLED/REJECTED jobs only; finalised reports are retained.', UTC_TIMESTAMP(6)),
    ('delivery-records', 365, TRUE,
     'Operational record of report delivery (Q92 founder/legal confirm)',
     'Terminal delivery requests with attempts and webhook events.', UTC_TIMESTAMP(6)),
    ('audit-events', NULL, FALSE,
     'Legal/audit evidence - archived, never deleted (Q92 founder/legal confirm)',
     'platform_audit_events and the frozen legacy audit_events archive are kept indefinitely.', UTC_TIMESTAMP(6)),
    ('sync-conflicts', 180, TRUE,
     'Operational record of offline sync conflicts (Q92 founder/legal confirm)',
     'RESOLVED conflicts only; OPEN conflicts are never purged.', UTC_TIMESTAMP(6)),
    ('webhook-deliveries', 90, TRUE,
     'Operational record of outbound webhook delivery (Q92 founder/legal confirm)',
     'SENT/FAILED/DEAD deliveries only; PENDING retries are kept.', UTC_TIMESTAMP(6)),
    ('idempotency-keys', 30, TRUE,
     'Data minimisation - replay window has passed (Q92 founder/legal confirm)',
     'account_idempotency_keys and platform_idempotency_keys.', UTC_TIMESTAMP(6)),
    ('notification-inbox', 180, TRUE,
     'Data minimisation - read notifications only (Q92 founder/legal confirm)',
     'Unread notifications are kept.', UTC_TIMESTAMP(6)),
    ('rate-limit-buckets', 1, TRUE,
     'Data minimisation - ephemeral counter state (Q92 founder/legal confirm)',
     'Expired buckets only.', UTC_TIMESTAMP(6)),
    ('sso-login-states', 1, TRUE,
     'Data minimisation - ephemeral single-use login state (Q92 founder/legal confirm)',
     'Consumed or expired states only.', UTC_TIMESTAMP(6)),
    ('expired-refresh-tokens', 30, TRUE,
     'Security - reuse detection window after expiry/revocation (Q92 founder/legal confirm)',
     'Expired or revoked tokens past the reuse-detection window.', UTC_TIMESTAMP(6)),
    ('worker-leases', 30, TRUE,
     'Operational - stale lease diagnostics only (Q92 founder/legal confirm)',
     'Leases expired for longer than the grace period; the next tick recreates them.', UTC_TIMESTAMP(6)),
    ('soft-deleted-evidence', 365, TRUE,
     'Data minimisation - deleted evidence derivatives (Q92 founder/legal confirm)',
     'Soft-deleted evidence on non-FINALIZED jobs; per-org evidence_retention_days overrides, retention_hold blocks.',
     UTC_TIMESTAMP(6));

CREATE TABLE org_data_export_jobs (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    requested_by BINARY(16) NOT NULL,
    status VARCHAR(16) NOT NULL,
    storage_key VARCHAR(512) NULL,
    bytes BIGINT NULL,
    entry_count INT NULL,
    failure_reason VARCHAR(500) NULL,
    expires_at DATETIME(6) NULL,
    completed_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_org_data_export_jobs PRIMARY KEY (id),
    CONSTRAINT fk_org_data_export_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT ck_org_data_export_status CHECK (
        status IN ('QUEUED', 'RUNNING', 'READY', 'FAILED', 'EXPIRED'))
);

CREATE INDEX ix_org_data_export_org_created
    ON org_data_export_jobs (organisation_id, created_at);
CREATE INDEX ix_org_data_export_due
    ON org_data_export_jobs (status, created_at);

CREATE TABLE org_data_export_links (
    id BINARY(16) NOT NULL,
    export_id BINARY(16) NOT NULL,
    token_hash BINARY(32) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    used_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_org_data_export_links PRIMARY KEY (id),
    CONSTRAINT uq_org_data_export_link_token UNIQUE (token_hash),
    CONSTRAINT fk_org_data_export_link_export FOREIGN KEY (export_id)
        REFERENCES org_data_export_jobs (id)
);

CREATE INDEX ix_org_data_export_links_export
    ON org_data_export_links (export_id, expires_at);

CREATE TABLE org_data_delete_requests (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    requested_by BINARY(16) NOT NULL,
    status VARCHAR(24) NOT NULL,
    reason VARCHAR(500) NULL,
    confirmed_by BINARY(16) NULL,
    confirmed_at DATETIME(6) NULL,
    rejected_by BINARY(16) NULL,
    rejected_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_org_data_delete_requests PRIMARY KEY (id),
    CONSTRAINT fk_org_data_delete_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT ck_org_data_delete_status CHECK (
        status IN ('PENDING_REVIEW', 'CONFIRMED', 'REJECTED', 'CANCELLED'))
);

CREATE INDEX ix_org_data_delete_org_created
    ON org_data_delete_requests (organisation_id, created_at);
