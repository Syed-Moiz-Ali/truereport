-- JC-04 (M1): technician job-creation toggles (technician-job-creation.md §2.3,
-- founder decision D-J1: branch default ON, per-technician override wins).
--
-- Expand-only, additive:
--   * workshops.technician_create_jobs - branch switch, DEFAULT TRUE so every
--     existing branch and every insert that omits it keeps today's behaviour.
--   * workshop_memberships.can_create_jobs - per-technician override,
--     NULLABLE with no default: NULL means "inherit the branch switch";
--     TRUE/FALSE win over the branch value.
--
-- No backfill or enforce phase is needed (existing rows inherit by definition).
--
-- Rollback: forward-only. Reverting the code leaves both columns in place and
-- the defaults reproduce the pre-card behaviour (creation allowed); dropping
-- them is the only down path and loses admins' toggle/override choices.
ALTER TABLE workshops
    ADD COLUMN technician_create_jobs BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE workshop_memberships
    ADD COLUMN can_create_jobs BOOLEAN NULL;
