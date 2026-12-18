-- M7-01: self-signup email verification tokens (M7-go-to-market §D/§J).
-- Pre-account by design: the row is keyed by the normalised email, never a
-- user FK - no user or tenant row exists before verification (§G.1).
-- Only the SHA-256 hash of the token is stored (BINARY(32)); the raw token
-- exists solely in the emailed link (mirrors password_reset_tokens, V160).
-- verify() rotates token_hash to the short-lived completion credential,
-- complete() stamps consumed_at (single use), expires_at is 24h from request.
-- Expand-only additive table. Rollback: forward-only repo - revert the code
-- and leave the table in place; dropping it would only lose pending signups.
CREATE TABLE signup_email_verifications (
    id BINARY(16) NOT NULL,
    email_normalized VARCHAR(320) NOT NULL,
    token_hash BINARY(32) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    consumed_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_signup_email_verifications PRIMARY KEY (id),
    CONSTRAINT uq_signup_email_verifications_token_hash UNIQUE (token_hash)
);

CREATE INDEX ix_signup_email_verifications_email
    ON signup_email_verifications (email_normalized);
