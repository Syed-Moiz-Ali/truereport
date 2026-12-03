-- Keyed, tenant-and-field-scoped equality indexes; no plaintext PII is added.
-- The application backfills encrypted records in bounded batches at startup.
ALTER TABLE platform_jobs
 ADD COLUMN vin_search CHAR(64) NULL,
 ADD COLUMN plate_search CHAR(64) NULL,
 ADD COLUMN customer_name_search CHAR(64) NULL,
 ADD COLUMN customer_phone_search CHAR(64) NULL,
 ADD COLUMN customer_email_search CHAR(64) NULL,
 ADD COLUMN search_indexed BOOLEAN NOT NULL DEFAULT FALSE;
CREATE INDEX ix_job_vin_search ON platform_jobs(workshop_id, vin_search);
CREATE INDEX ix_job_plate_search ON platform_jobs(workshop_id, plate_search);
CREATE INDEX ix_job_customer_name_search ON platform_jobs(workshop_id, customer_name_search);
CREATE INDEX ix_job_customer_phone_search ON platform_jobs(workshop_id, customer_phone_search);
CREATE INDEX ix_job_customer_email_search ON platform_jobs(workshop_id, customer_email_search);
