-- Historical unknown durations remain unknown; operators supply them on reschedule.
ALTER TABLE platform_jobs ADD COLUMN duration_minutes INT NULL,
 ADD CONSTRAINT ck_job_duration_positive CHECK (duration_minutes IS NULL OR duration_minutes > 0);
CREATE INDEX ix_job_technician_schedule
 ON platform_jobs(workshop_id, assigned_technician_id, scheduled_at);
