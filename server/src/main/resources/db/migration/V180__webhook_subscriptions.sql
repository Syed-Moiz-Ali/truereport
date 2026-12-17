-- M5-04 expand: outbound webhook subscriptions + delivery attempts
-- (M5-enterprise.md §D V178 row, renumbered to V180: repo max was V179,
-- AGENT-PLAYBOOK §c).
--
-- The outbox itself is NOT created here: the generic
-- platform_outbox_events table already exists (V100, Q33 closure read its
-- exact schema) and had zero writers - M5-04 adds the first writers
-- (OutboxWriter) and the fan-out worker. No column of it changes.
--
-- secret_enc is AES-GCM ciphertext written by SecretCipher under the
-- APP_ENCRYPTION_KEY key ring (never plaintext, never hashed: outbound
-- deliveries must be signed, so the secret has to be decryptable). The raw
-- secret is shown to the org admin exactly once at creation.
--
-- events is a comma-separated list of the webhook event catalogue
-- (WebhookEventType). Deliveries reference the outbox event id in event_id:
-- UNIQUE (subscription_id, event_id) is the dedupe key - one event fans out
-- to one delivery per subscribed webhook, and a receiver can still dedupe
-- retries on the stable event_id header. status: PENDING retries with
-- backoff, SENT on 2xx, FAILED terminal (non-retryable 4xx or a disabled
-- subscription), DEAD after the attempt budget.
--
-- Rollback: forward-only repo (T5). The migration is additive (two new
-- tables); before release it can be dropped, losing only webhook config
-- which an org admin can re-enter (delivery history is then lost too).
-- Never edit this file once applied.

CREATE TABLE webhook_subscriptions (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    url VARCHAR(500) NOT NULL,
    secret_enc VARBINARY(512) NOT NULL,
    events VARCHAR(255) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    description VARCHAR(255) NULL,
    created_by BINARY(16) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_webhook_subscriptions PRIMARY KEY (id),
    CONSTRAINT fk_webhook_subscriptions_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id)
);

CREATE INDEX ix_webhook_subscriptions_organisation
    ON webhook_subscriptions (organisation_id, active);

CREATE TABLE webhook_deliveries (
    id BINARY(16) NOT NULL,
    subscription_id BINARY(16) NOT NULL,
    event_id VARCHAR(64) NOT NULL,
    event_type VARCHAR(80) NOT NULL,
    payload_json TEXT NOT NULL,
    status VARCHAR(20) NOT NULL,
    attempts INT NOT NULL DEFAULT 0,
    last_attempt_at DATETIME(6) NULL,
    response_status INT NULL,
    next_retry_at DATETIME(6) NULL,
    last_error VARCHAR(500) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_webhook_deliveries PRIMARY KEY (id),
    CONSTRAINT uk_webhook_deliveries_subscription_event
        UNIQUE (subscription_id, event_id),
    CONSTRAINT fk_webhook_deliveries_subscription FOREIGN KEY (subscription_id)
        REFERENCES webhook_subscriptions (id),
    CONSTRAINT ck_webhook_deliveries_status CHECK (
        status IN ('PENDING', 'SENT', 'FAILED', 'DEAD'))
);

CREATE INDEX ix_webhook_deliveries_due ON webhook_deliveries (status, next_retry_at);
CREATE INDEX ix_webhook_deliveries_subscription
    ON webhook_deliveries (subscription_id, created_at);
