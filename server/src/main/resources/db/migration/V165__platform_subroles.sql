-- M2-01: platform sub-roles. platform_admin boolean stays as the synced
-- transition flag (platform_role IS NOT NULL); dropped in M6. Backfill:
-- existing platform admins become OWNER (founder-account semantics).
-- Column stays nullable: defensive legacy rows (NULL role + true boolean)
-- resolve to OWNER in code (User.effectivePlatformRole).
ALTER TABLE users
    ADD COLUMN platform_role VARCHAR(32) NULL;

ALTER TABLE users
    ADD CONSTRAINT chk_users_platform_role
    CHECK (platform_role IN ('OWNER', 'BILLING', 'SUPPORT_RO'));

UPDATE users
SET platform_role = 'OWNER'
WHERE platform_admin = 1 AND platform_role IS NULL;
