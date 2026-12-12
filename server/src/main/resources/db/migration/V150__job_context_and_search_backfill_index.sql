ALTER TABLE platform_jobs
 MODIFY COLUMN vehicle_type VARCHAR(60) NULL,
 MODIFY COLUMN service_type VARCHAR(60) NULL,
 MODIFY COLUMN scope VARCHAR(60) NULL;
CREATE INDEX ix_job_search_backfill ON platform_jobs(search_indexed, id);
