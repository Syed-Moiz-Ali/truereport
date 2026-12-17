-- M5-05 (M5-enterprise §D): plan feature switches. The spec's V177 row is
-- renumbered to V181 (repo max was V180 at implementation start,
-- AGENT-PLAYBOOK §c).
--
-- Additive expand-only columns on the existing plans catalogue; no backfill of
-- other tables and no enforce phase (NOT NULL DEFAULT covers every existing
-- row). The tier seeding below is PROPOSED per §D (SSO Enterprise; API keys,
-- webhooks and SMS Growth+; WhatsApp Enterprise; push all) and stays
-- founder-confirmable in the M5 review - the platform billing console edits
-- the values, no code changes them.
--
-- Rollback: forward-only repo. Reverting the code leaves the columns in place
-- and every pre-card behaviour is unchanged (nothing reads them until its
-- feature card wires them); dropping them is the only down path and loses
-- operator overrides of the seeded defaults.
ALTER TABLE plans
    ADD COLUMN sso_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN api_keys_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN webhooks_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN sms_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN whatsapp_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN push_enabled BOOLEAN NOT NULL DEFAULT TRUE;

-- §D seeded tiers (PROPOSED): Growth gets the collaboration + SMS features,
-- Enterprise adds SSO and WhatsApp, push is everywhere. Idempotent by code in
-- case an operator already renamed/created tiers.
UPDATE plans SET api_keys_enabled = TRUE, webhooks_enabled = TRUE, sms_enabled = TRUE
WHERE code IN ('GROWTH', 'ENTERPRISE');

UPDATE plans SET sso_enabled = TRUE, whatsapp_enabled = TRUE
WHERE code = 'ENTERPRISE';
