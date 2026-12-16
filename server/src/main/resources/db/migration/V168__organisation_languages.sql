-- L4-01: per-organisation UI language subset and default.
--
-- enabled_languages is a CSV of language codes ('en,ar'); NULL or empty means
-- every platform-supported language stays enabled, which is also the rollback
-- (ignore both columns -> previous behaviour). default_language NULL means the
-- platform default (en).
--
-- No foreign key to platform_languages on purpose: that registry is runtime
-- data (codes can be retired/re-created) while this is tenant config, and a
-- MySQL CHECK cannot validate CSV members. The server intersects both columns
-- with the platform-supported list at read time and ignores unknown codes, so
-- stale values can never lock a user out.
ALTER TABLE organisations
    ADD COLUMN enabled_languages VARCHAR(120) NULL,
    ADD COLUMN default_language VARCHAR(16) NULL;
