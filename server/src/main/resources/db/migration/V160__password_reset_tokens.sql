-- M0-06: single-use password reset tokens (forgot-password backend).
-- Mirror refresh_tokens (V1): BINARY(16) UUIDs, SHA-256 token hash stored
-- as BINARY(32), raw token never persisted. Expand-only additive table;
-- rollback = revert code and leave the table in place (forward-only).
CREATE TABLE password_reset_tokens (
    id BINARY(16) NOT NULL,
    user_id BINARY(16) NOT NULL,
    token_hash BINARY(32) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    consumed_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    ip_hash BINARY(32) NULL,
    CONSTRAINT pk_password_reset_tokens PRIMARY KEY (id),
    CONSTRAINT fk_password_reset_user FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT uq_password_reset_token_hash UNIQUE (token_hash)
);

CREATE INDEX ix_password_reset_user ON password_reset_tokens (user_id);
