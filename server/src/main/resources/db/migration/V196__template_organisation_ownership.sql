-- TPL2-01: organisation template ownership scope (repo max V195 verified).
--
-- platform_templates already carries scope PLATFORM/WORKSHOP + workshop_id
-- (V146 Java migration). This widens the scope CHECK to ORGANISATION and adds
-- the owning organisation:
--   PLATFORM      -> organisation_id NULL, workshop_id NULL (global, read-only
--                    to tenants; V194 deliberately kept this table unchanged
--                    because the ORG column did not exist yet)
--   ORGANISATION  -> organisation_id NOT NULL, workshop_id NULL (visible to
--                    every branch of that organisation)
--   WORKSHOP      -> workshop_id NOT NULL (private to that branch)
--
-- WORKSHOP rows are backfilled with their workshop's organisation
-- (workshops.organisation_id is NOT NULL since V164) as the denormalised
-- owner used by the availability predicate. PLATFORM rows stay NULL.
--
-- Expand only. Rollback (forward-only repo): delete any ORGANISATION rows
-- (none are created by this migration), drop ck_platform_template_scope,
-- re-add the V146 CHECK (scope IN ('PLATFORM','WORKSHOP')), then drop the FK,
-- index and column. Existing PLATFORM/WORKSHOP rows keep working throughout.

ALTER TABLE platform_templates
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD CONSTRAINT fk_platform_templates_organisation
        FOREIGN KEY (organisation_id) REFERENCES organisations (id),
    ADD INDEX ix_platform_templates_organisation (organisation_id);

UPDATE platform_templates pt
JOIN workshops w ON w.id = UNHEX(REPLACE(pt.workshop_id, '-', ''))
SET pt.organisation_id = w.organisation_id
WHERE pt.scope = 'WORKSHOP' AND pt.organisation_id IS NULL;

ALTER TABLE platform_templates
    DROP CHECK ck_platform_template_scope;

ALTER TABLE platform_templates
    ADD CONSTRAINT ck_platform_template_scope CHECK (
        (scope = 'PLATFORM' AND organisation_id IS NULL AND workshop_id IS NULL)
        OR (scope = 'ORGANISATION' AND organisation_id IS NOT NULL
            AND workshop_id IS NULL)
        OR (scope = 'WORKSHOP' AND workshop_id IS NOT NULL)
    );
