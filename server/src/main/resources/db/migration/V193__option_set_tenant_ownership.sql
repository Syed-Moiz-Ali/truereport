-- O5-01: tenant ownership for option sets (repo max V192 verified).
--
-- NULL organisation_id = platform-global set, managed by platform admins.
-- Non-null = owned by that organisation: visible only to that tenant (and
-- platform admins), writable only by its ORG_OWNER/ORG_ADMIN. Values inherit
-- ownership through their set, so platform_option_values gains no column.
--
-- Code uniqueness is deliberately unchanged (uq_platform_option_set_code):
-- (organisation_id, code) cannot enforce global uniqueness under MySQL NULL
-- semantics (NULLs compare distinct), and the set code is a cross-module key
-- (issue-field links resolve sets by code, label keys derive from it,
-- snapshots carry it), so one code per scope would collide silently. A tenant
-- duplicate-to-customize mints a distinct _COPY code instead.
--
-- Expand only. Rollback (forward-only repo): drop the FK, index and column.
-- Every row is NULL at this point, so nothing is lost except tenant ownership.

ALTER TABLE platform_option_sets
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD CONSTRAINT fk_platform_option_sets_organisation
        FOREIGN KEY (organisation_id) REFERENCES organisations (id),
    ADD INDEX ix_platform_option_sets_organisation (organisation_id);
