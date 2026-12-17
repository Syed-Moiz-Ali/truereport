-- M5-02 expand: organisation API keys (M5-enterprise.md §D `api_keys`,
-- renumbered to V179: repo max was V178, AGENT-PLAYBOOK §c).
--
-- Raw key material is NEVER stored. key_hash is SHA-256(raw key) as
-- BINARY(32) UNIQUE - the same pattern as refresh_tokens.token_hash - and
-- key_prefix keeps only the first 12 characters of the raw key ("tr_" + 9)
-- for display/identification, like a token id. The raw key is returned once
-- at creation and can never be recovered afterwards.
--
-- organisation_id is required (every key is org-owned). workshop_id NULL is
-- an org-wide key: per Q89 (spec default stands) it is read-only, a key with
-- write scopes (jobs:create) must be branch-bound. scopes is a comma-
-- separated list of the v1 catalogue (jobs:read, jobs:create, reports:read).
-- expires_at NULL = no expiry; revoked_at is checked on every request (no
-- cache: revocation is immediate, §G.3).
--
-- Rollback: forward-only repo (T5). The migration is additive (one new
-- table); before release it can be dropped, losing only key rows which org
-- admins can regenerate. Never edit this file once applied.

CREATE TABLE api_keys (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    workshop_id BINARY(16) NULL,
    name VARCHAR(120) NOT NULL,
    key_prefix VARCHAR(12) NOT NULL,
    key_hash BINARY(32) NOT NULL,
    scopes VARCHAR(255) NOT NULL,
    expires_at DATETIME(6) NULL,
    revoked_at DATETIME(6) NULL,
    last_used_at DATETIME(6) NULL,
    last_used_ip_hash BINARY(32) NULL,
    created_by BINARY(16) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_api_keys PRIMARY KEY (id),
    CONSTRAINT uk_api_keys_key_hash UNIQUE (key_hash),
    CONSTRAINT fk_api_keys_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT fk_api_keys_workshop FOREIGN KEY (workshop_id)
        REFERENCES workshops (id),
    INDEX ix_api_keys_organisation_revoked (organisation_id, revoked_at)
);
