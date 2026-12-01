-- QA-A1: scheduled_at was stored as Dubai wall clock; the contract is now UTC instants.
--
-- Pre-migration audit (2026-11-30, dev database):
--   SELECT COUNT(*), COUNT(scheduled_at), MIN(scheduled_at), MAX(scheduled_at)
--   FROM platform_jobs;  -->  (66, 3, 2026-12-15 14:00, 2026-12-15 14:00)
-- All non-null rows share the same value produced by the old convention
-- (Dubai wall clock of the sent instant), so a uniform -4h shift recovers UTC.
-- inspection_jobs.scheduled_at has 0 non-null rows and needs no backfill.
--
-- Verification after migrate:
--   SELECT reference, status, scheduled_at FROM platform_jobs
--   WHERE scheduled_at IS NOT NULL;
--   Expect 2026-12-15 10:00:00 for the audited rows.
--
-- Rollback (only before any new-code writes; new code stores UTC):
--   UPDATE platform_jobs SET scheduled_at = scheduled_at + INTERVAL 4 HOUR
--   WHERE scheduled_at IS NOT NULL;

UPDATE platform_jobs
SET scheduled_at = scheduled_at - INTERVAL 4 HOUR
WHERE scheduled_at IS NOT NULL;
