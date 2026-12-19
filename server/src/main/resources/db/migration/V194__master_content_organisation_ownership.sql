-- C6-01: organisation ownership for master content (repo max V193 verified).
--
-- NULL organisation_id = platform-global content, managed by platform admins.
-- Non-null = owned by that organisation: visible only to that tenant (and
-- platform admins), writable only by its ORG_OWNER/ORG_ADMIN. Versions inherit
-- ownership through their parent (platform_item_versions through
-- platform_items, platform_category_versions through platform_categories), so
-- they gain no column.
--
-- platform_templates is deliberately unchanged: it already carries
-- scope PLATFORM/WORKSHOP + workshop_id, and a WORKSHOP template belongs to a
-- workshop whose organisation_id is the tenant owner. Adding organisation_id
-- there would duplicate that ownership chain.
--
-- Expand only. Rollback (forward-only repo): drop the FKs, indexes and columns.
-- Every row is NULL at this point, so nothing is lost except tenant ownership.

ALTER TABLE platform_categories
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD CONSTRAINT fk_platform_categories_organisation
        FOREIGN KEY (organisation_id) REFERENCES organisations (id),
    ADD INDEX ix_platform_categories_organisation (organisation_id);

ALTER TABLE platform_items
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD CONSTRAINT fk_platform_items_organisation
        FOREIGN KEY (organisation_id) REFERENCES organisations (id),
    ADD INDEX ix_platform_items_organisation (organisation_id);
