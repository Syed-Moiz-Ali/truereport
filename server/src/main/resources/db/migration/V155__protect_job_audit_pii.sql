-- Existing audit history is preserved. Application backfill encrypts only named
-- customer/vehicle PII values; identifiers, actions, timestamps and reasons remain.
ALTER TABLE platform_audit_events ADD COLUMN pii_protected BOOLEAN NOT NULL DEFAULT FALSE;
CREATE INDEX ix_audit_job_pii_backfill ON platform_audit_events(entity_type,action_code,pii_protected,id);
