-- Preserve historical implicit acceptance; new assignments explicitly invite.
ALTER TABLE platform_jobs ADD COLUMN assignment_status VARCHAR(20) NOT NULL DEFAULT 'ACCEPTED',
 ADD CONSTRAINT ck_job_assignment_status CHECK
 (assignment_status IN ('INVITED', 'ACCEPTED', 'DECLINED', 'REVOKED'));
ALTER TABLE platform_job_assignments
 ADD COLUMN status VARCHAR(20) NOT NULL DEFAULT 'ACCEPTED',
 ADD COLUMN accepted_at DATETIME(6) NULL,
 ADD COLUMN declined_at DATETIME(6) NULL,
 ADD COLUMN decline_reason VARCHAR(255) NULL,
 ADD CONSTRAINT ck_assignment_decision_status CHECK
 (status IN ('INVITED', 'ACCEPTED', 'DECLINED', 'REVOKED'));
UPDATE platform_jobs SET assignment_status='REVOKED' WHERE assigned_technician_id IS NULL;
UPDATE platform_job_assignments SET status='REVOKED' WHERE unassigned_at IS NOT NULL;
