-- Preserve historical rows and tokens; revoke unsafe links rather than deleting them.
ALTER TABLE platform_public_links ADD COLUMN expires_at DATETIME(6) NULL;

UPDATE platform_public_links l
JOIN platform_jobs j ON j.id = l.job_id
SET l.status = 'REVOKED', l.revoked_at = UTC_TIMESTAMP(6),
    l.revocation_reason = 'Publication integrity repair: missing approved publication',
    l.updated_at = UTC_TIMESTAMP(6), l.version = l.version + 1
WHERE l.status = 'ACTIVE'
  AND (j.status <> 'PUBLISHED' OR j.review_status <> 'APPROVED'
       OR j.consent_granted = FALSE OR l.report_version_id IS NULL);

-- Deterministic survivor for previously duplicated links. Earlier URLs cease to work.
UPDATE platform_public_links older
JOIN platform_public_links newer ON newer.job_id = older.job_id
 AND newer.status = 'ACTIVE'
 AND (newer.created_at > older.created_at
      OR (newer.created_at = older.created_at AND newer.id > older.id))
SET older.status = 'REVOKED', older.revoked_at = UTC_TIMESTAMP(6),
    older.revocation_reason = 'Publication integrity repair: superseded duplicate',
    older.updated_at = UTC_TIMESTAMP(6), older.version = older.version + 1
WHERE older.status = 'ACTIVE';

-- MySQL supports nullable generated-column unique indexes instead of partial indexes.
ALTER TABLE platform_public_links
 ADD COLUMN active_job_id VARCHAR(36)
     GENERATED ALWAYS AS (CASE WHEN status = 'ACTIVE' THEN job_id ELSE NULL END) STORED,
 ADD CONSTRAINT uq_platform_public_link_active_job UNIQUE (active_job_id);

UPDATE platform_public_links
SET expires_at = DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 30 DAY)
WHERE status = 'ACTIVE' AND expires_at IS NULL;

CREATE INDEX ix_platform_evidence_job_hash ON platform_evidence_assets (job_id, sha256, status);
