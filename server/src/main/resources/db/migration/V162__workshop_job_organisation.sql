-- M1-04 expand: denormalised organisation_id on workshops + platform_jobs (spec §D V162).
-- workshops is BINARY(16)-world -> FK. platform_jobs is a VARCHAR(36)-world table
-- (its workshop_id itself carries no FK to workshops, V105/V146) so its
-- organisation_id is VARCHAR(36) (dashed UUID form, same representation as its
-- workshop_id) with an index only; integrity is via the V163 backfill derivation.
-- Enforce (NOT NULL/FKs) is the separate V164 step after founder report review.

ALTER TABLE workshops
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD CONSTRAINT fk_workshops_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    ADD INDEX ix_workshops_organisation (organisation_id);

ALTER TABLE platform_jobs
    ADD COLUMN organisation_id VARCHAR(36) NULL,
    ADD INDEX ix_platform_jobs_organisation_created (organisation_id, created_at);
