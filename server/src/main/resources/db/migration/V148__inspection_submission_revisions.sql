CREATE TABLE platform_job_submissions (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    job_id VARCHAR(36) NOT NULL,
    revision INT NOT NULL,
    snapshot_json LONGTEXT NOT NULL,
    snapshot_hash VARCHAR(64) NOT NULL,
    submitted_by VARCHAR(36) NOT NULL,
    submitted_at DATETIME(6) NOT NULL,
    CONSTRAINT uq_job_submission_revision UNIQUE (job_id, revision),
    CONSTRAINT fk_job_submission_job FOREIGN KEY (job_id) REFERENCES platform_jobs(id)
);

ALTER TABLE platform_job_assignments ADD COLUMN end_reason VARCHAR(255) NULL;
ALTER TABLE platform_jobs ADD COLUMN rejected_at DATETIME(6) NULL,
    ADD COLUMN rejected_by VARCHAR(36) NULL;

-- Approval decisions provide the historical rejection time/actor; do not invent them.
UPDATE platform_jobs j
JOIN platform_job_approvals a ON a.job_id = j.id AND a.decision = 'REJECTED'
LEFT JOIN platform_job_approvals newer ON newer.job_id = a.job_id
 AND newer.decision = 'REJECTED'
 AND (newer.approved_at > a.approved_at OR
      (newer.approved_at = a.approved_at AND newer.id > a.id))
SET j.rejected_at = a.approved_at, j.rejected_by = a.approved_by,
    j.approved_at = NULL, j.approved_by = NULL
WHERE j.status = 'REJECTED' AND newer.id IS NULL;

UPDATE platform_jobs SET published_at = NULL WHERE publication_status <> 'PUBLISHED';
