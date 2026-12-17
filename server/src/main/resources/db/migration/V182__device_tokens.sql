-- M5-07 expand: push device tokens (M5-enterprise.md §D `device_tokens`,
-- renumbered to V182: repo max was V181, AGENT-PLAYBOOK §c).
--
-- Token material is NEVER stored in clear: token_enc is the SecretCipher
-- (AES-GCM) ciphertext, exactly like other stored secrets, and token_hash is
-- SHA-256(token) so registration dedupes and delivery looks rows up without
-- decrypting every token. The UNIQUE key is §D's (user_id, platform,
-- token_hash): one row per device token per user, so re-login with the same
-- FCM/APNs token refreshes the row instead of duplicating it (§G.7).
--
-- organisation_id is the caller's active organisation at registration time
-- (nullable: a platform-scoped user has none) - it is context for operators,
-- NOT the scoping key: tokens belong to the user, and a push send selects
-- every ACTIVE token of that user.
--
-- active is a soft switch: sign-out deactivates (§G.7 best-effort) and a
-- provider UNREGISTERED answer (FCM 404/410) deactivates too, while the row
-- stays for audit. last_seen_at is refreshed on every (re-)registration.
--
-- Rollback: forward-only repo (T5). The migration is additive (one new
-- table); before release it can be dropped, losing only registrations which
-- clients re-create on their next login. Never edit this file once applied.

CREATE TABLE device_tokens (
    id BINARY(16) NOT NULL,
    user_id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NULL,
    app_client VARCHAR(40) NOT NULL,
    platform VARCHAR(16) NOT NULL,
    token_enc VARBINARY(1024) NOT NULL,
    token_hash BINARY(32) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    last_seen_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_device_tokens PRIMARY KEY (id),
    CONSTRAINT uk_device_tokens_user_platform_token UNIQUE (user_id, platform, token_hash),
    CONSTRAINT ck_device_tokens_platform CHECK (platform IN ('ANDROID', 'IOS', 'WEB')),
    CONSTRAINT fk_device_tokens_user FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT fk_device_tokens_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    INDEX ix_device_tokens_user_active (user_id, active),
    INDEX ix_device_tokens_token_hash (token_hash)
);
