-- JC-01 (M1): platform_jobs.source records who created the job
-- (ADMIN = workshop admin, TECHNICIAN = technician self-created).
-- Expand -> backfill -> enforce in one file: every existing row was
-- admin-created (technician-job-creation.md 1a: no technician create path
-- existed before JC-02), and the DEFAULT keeps raw SQL fixtures and any
-- un-updated insert working until code passes the value explicitly.
--
-- Rollback: forward-only. Reverting the code leaves the column in place
-- (default 'ADMIN', no read path depends on it outside the creation core);
-- dropping the column + ck_platform_jobs_source is the only down path and
-- loses the source values recorded for technician-created jobs.
ALTER TABLE platform_jobs
    ADD COLUMN source VARCHAR(16) NULL AFTER organisation_id;

UPDATE platform_jobs SET source = 'ADMIN' WHERE source IS NULL;

ALTER TABLE platform_jobs
    MODIFY COLUMN source VARCHAR(16) NOT NULL DEFAULT 'ADMIN';

ALTER TABLE platform_jobs
    ADD CONSTRAINT ck_platform_jobs_source CHECK (source IN ('ADMIN', 'TECHNICIAN'));
