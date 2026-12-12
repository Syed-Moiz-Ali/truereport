-- Equality grouping uses a tenant-scoped keyed token, never a plaintext name.
ALTER TABLE platform_jobs
 ADD COLUMN customer_name_identity CHAR(64) NULL,
 ADD COLUMN customer_identity_indexed BOOLEAN NOT NULL DEFAULT FALSE;
CREATE INDEX ix_customer_identity_backfill ON platform_jobs(customer_identity_indexed,id);
CREATE INDEX ix_job_customer_analytics ON platform_jobs(workshop_id,created_at,customer_name_identity);
