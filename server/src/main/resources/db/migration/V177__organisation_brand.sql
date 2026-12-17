-- M4-01 expand: organisation-owned brand profile (M4-white-label.md §D,
-- renumbered to V177: repo max was V176, AGENT-PLAYBOOK §c).
--
-- Brand belongs to the ORGANISATION (ADR-4) and branches inherit it in v1:
-- there are deliberately no branch columns. Every column is nullable and
-- NULL means "inherit the platform default", so no backfill is needed and
-- unbranded organisations render today's TrueReport look unchanged.
--
-- logo_key is an ObjectStorage key under the organisation prefix
-- (orgs/{oid}/brand/logo.{png|jpg}) written by BrandAssetService - never a
-- public URL. Colors are #RRGGBB validated by the branding service (M4-02);
-- support_email is presentation data for public/PDF surfaces (M4-05).
--
-- Rollback: forward-only repo (T5). Clearing the columns reverts to default
-- branding; before release the additive columns can be dropped, losing only
-- tenant brand choices. Never edit this file once applied.

ALTER TABLE organisations
    ADD COLUMN brand_name VARCHAR(120) NULL,
    ADD COLUMN logo_key VARCHAR(255) NULL,
    ADD COLUMN primary_color CHAR(7) NULL,
    ADD COLUMN accent_color CHAR(7) NULL,
    ADD COLUMN support_email VARCHAR(320) NULL;
