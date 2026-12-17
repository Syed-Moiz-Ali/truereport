-- JC-03 (M1): platform_template_versions.self_service_enabled opts a template
-- version into technician self-service (technician-job-creation.md D-J5:
-- opt-in per template version, default OFF - admins explicitly enable the
-- templates technicians may use).
--
-- Expand-only, additive: the column has a DEFAULT, so every existing row and
-- every insert that omits it keeps working. No backfill or enforce phase.
--
-- Rollback: forward-only. Reverting the code leaves the column in place
-- (default FALSE, no read path outside the technician gates); dropping the
-- column is the only down path and loses which templates admins had enabled.
ALTER TABLE platform_template_versions
    ADD COLUMN self_service_enabled BOOLEAN NOT NULL DEFAULT FALSE;
