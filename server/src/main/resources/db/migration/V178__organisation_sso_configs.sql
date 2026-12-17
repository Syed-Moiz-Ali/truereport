-- M5-01 expand: per-organisation OIDC SSO configuration
-- (M5-enterprise.md §D `org_sso_configs`, renumbered to V178: repo max was
-- V177, AGENT-PLAYBOOK §c; table named in full per repo convention).
--
-- One IdP per organisation in v1: organisation_id is both PK and FK, so the
-- one-per-org rule is the primary key itself. client_secret_enc is AES-GCM
-- ciphertext written by SecretCipher under the APP_ENCRYPTION_KEY key ring
-- (never plaintext; NULL until a secret is stored). enabled defaults FALSE:
-- a stored config is inert until a platform OWNER explicitly enables it, and
-- the login flow (M5-09) must check it before starting an OIDC chase.
-- jit_provisioning stays FALSE in v1 (§C: admins pre-create memberships,
-- email match only). provider_type is OIDC-only; SAML is explicitly out of M5.
--
-- Rollback: forward-only repo (T5). The migration is additive (one new
-- table); before release it can be dropped, losing only stored IdP config a
-- platform owner can re-enter. Never edit this file once applied.

CREATE TABLE organisation_sso_configs (
    organisation_id BINARY(16) NOT NULL,
    provider_type VARCHAR(24) NOT NULL DEFAULT 'OIDC',
    issuer_url VARCHAR(255) NOT NULL,
    client_id VARCHAR(190) NOT NULL,
    client_secret_enc VARBINARY(512) NULL,
    scopes VARCHAR(255) NULL,
    enabled BOOLEAN NOT NULL DEFAULT FALSE,
    jit_provisioning BOOLEAN NOT NULL DEFAULT FALSE,
    disabled_at DATETIME(6) NULL,
    created_by BINARY(16) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_organisation_sso_configs PRIMARY KEY (organisation_id),
    CONSTRAINT fk_org_sso_configs_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT ck_org_sso_configs_provider CHECK (provider_type IN ('OIDC'))
);
