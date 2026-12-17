-- M3-08: payment gateway webhook intake seam (spec M3-billing.md §D's
-- payment_webhook_events, renumbered to V176: repo max was V175,
-- AGENT-PLAYBOOK §c).
--
-- Manual invoicing stays the shipped model (decision #3): no gateway provider
-- exists yet, so this table only records signed events once one is
-- configured. Payloads are NOT stored - only their SHA-256 hash (§J abuse
-- note) - and (provider, provider_event_id) is the idempotency key: a
-- redelivered event is a no-op, never a second ledger payment.
--
-- Rollback: forward-only repo (T5). The migration is additive (one new table,
-- nothing else touched); a rollback before release is dropping it - the only
-- loss is webhook receipts, which the provider can redeliver. Never edit this
-- file once applied.

CREATE TABLE payment_webhook_events (
    id BINARY(16) NOT NULL,
    provider VARCHAR(24) NOT NULL,
    provider_event_id VARCHAR(160) NOT NULL,
    payload_hash BINARY(32) NOT NULL,
    received_at DATETIME(6) NOT NULL,
    processed_at DATETIME(6) NULL,
    CONSTRAINT pk_payment_webhook_events PRIMARY KEY (id),
    CONSTRAINT uq_payment_webhook_events_provider_event UNIQUE (provider, provider_event_id)
);
