-- M5-09 expand: single-use OIDC state/nonce rows (M5-enterprise.md §E).
--
-- The authorize redirect carries a random state; only its SHA-256 hash is
-- stored (refresh-token pattern) together with the nonce the callback must
-- find in the ID token, the redirect_uri used for the token exchange (it
-- must match byte-for-byte) and a short expiry. The callback consumes the
-- row atomically (UPDATE ... WHERE consumed_at IS NULL AND expires_at > now),
-- so a replayed, expired or forged state is rejected. Expired rows are
-- pruned opportunistically at the next authorize start - no scheduler.
--
-- Rollback: forward-only repo (T5). Additive ephemeral table; dropping it
-- only invalidates in-flight logins (the user restarts the flow). Never edit
-- this file once applied.

CREATE TABLE sso_login_states (
    id BINARY(16) NOT NULL,
    state_hash BINARY(32) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    nonce VARCHAR(64) NOT NULL,
    redirect_uri VARCHAR(500) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    consumed_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_sso_login_states PRIMARY KEY (id),
    CONSTRAINT uq_sso_login_states_hash UNIQUE (state_hash),
    CONSTRAINT fk_sso_login_states_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    INDEX ix_sso_login_states_expires (expires_at)
);
