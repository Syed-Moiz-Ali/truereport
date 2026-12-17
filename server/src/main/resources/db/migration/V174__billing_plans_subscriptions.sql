-- M3-01: billing foundation (spec M3-billing.md §D, V170-V171 tables renumbered:
-- repo max was V173 at implementation start, AGENT-PLAYBOOK §c).
-- Plans catalogue + exactly one subscription per organisation + usage counters
-- (incremented in the caller's transaction by M3-02) + append-only events.
-- Money is AED minor units (fils) end to end (decision #2); VAT 5% = 500 bps.
--
-- Rollback: forward-only repo (T5). The migration is additive (four new tables,
-- no existing column touched); a rollback before release is dropping the four
-- tables - that loses only the seeded catalogue and trial rows, which the
-- migration re-creates on the next run. Never edit this file once applied.

CREATE TABLE plans (
    id BINARY(16) NOT NULL,
    code VARCHAR(32) NOT NULL,
    name VARCHAR(120) NOT NULL,
    price_minor BIGINT NOT NULL,
    currency VARCHAR(3) NOT NULL DEFAULT 'AED',
    vat_rate_bps INT NOT NULL DEFAULT 500,
    included_seats INT NOT NULL,
    included_branches INT NOT NULL,
    included_jobs_monthly INT NOT NULL,
    storage_soft_bytes BIGINT NOT NULL,
    deliveries_soft_monthly INT NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order INT NOT NULL DEFAULT 0,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_plans PRIMARY KEY (id),
    CONSTRAINT uq_plans_code UNIQUE (code)
);

CREATE TABLE subscriptions (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    plan_id BINARY(16) NOT NULL,
    status VARCHAR(24) NOT NULL,
    current_period_start DATETIME(6) NOT NULL,
    current_period_end DATETIME(6) NOT NULL,
    trial_ends_at DATETIME(6) NULL,
    grace_ends_at DATETIME(6) NULL,
    provider VARCHAR(24) NOT NULL DEFAULT 'MANUAL',
    gateway_ref VARCHAR(120) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_subscriptions PRIMARY KEY (id),
    CONSTRAINT uq_subscriptions_organisation UNIQUE (organisation_id),
    CONSTRAINT fk_subscriptions_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT fk_subscriptions_plan FOREIGN KEY (plan_id) REFERENCES plans (id),
    CONSTRAINT ck_subscriptions_status CHECK (
        status IN ('TRIALING', 'ACTIVE', 'PAST_DUE', 'SUSPENDED', 'CANCELLED'))
);

CREATE INDEX ix_subscriptions_status_period_end
    ON subscriptions (status, current_period_end);

-- One row per organisation per month. PK is the natural key; the row is
-- upserted and incremented in the job-create / delivery-send transactions.
CREATE TABLE usage_counters (
    organisation_id BINARY(16) NOT NULL,
    period_start DATE NOT NULL,
    jobs_created INT NOT NULL DEFAULT 0,
    deliveries_sent INT NOT NULL DEFAULT 0,
    storage_bytes_snapshot BIGINT NOT NULL DEFAULT 0,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_usage_counters PRIMARY KEY (organisation_id, period_start),
    CONSTRAINT fk_usage_counters_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id)
);

-- Append-only audit of subscription transitions (§H). No update/delete path.
CREATE TABLE subscription_events (
    id BINARY(16) NOT NULL,
    subscription_id BINARY(16) NOT NULL,
    event_type VARCHAR(40) NOT NULL,
    payload_json TEXT NULL,
    occurred_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_subscription_events PRIMARY KEY (id),
    CONSTRAINT fk_subscription_events_subscription FOREIGN KEY (subscription_id)
        REFERENCES subscriptions (id)
);

-- PROPOSED tiers from §D (founder-confirmable: Q75 / founder checklist D4).
-- Prices exclude VAT, in fils (14900 = AED 149). Enterprise "unlimited"
-- branches are stored as 999. Storage uses binary GB (GiB) like the existing
-- storage caps (20 GB default = 21474836480 bytes). Idempotent by code.
INSERT INTO plans (id, code, name, price_minor, currency, vat_rate_bps,
                   included_seats, included_branches, included_jobs_monthly,
                   storage_soft_bytes, deliveries_soft_monthly, active, sort_order,
                   created_at, updated_at, version)
SELECT X'01970000000070008000000000000001', 'STARTER', 'Starter', 14900, 'AED', 500,
       5, 1, 200, 10737418240, 500, TRUE, 1,
       UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0
WHERE NOT EXISTS (SELECT 1 FROM plans WHERE code = 'STARTER');

INSERT INTO plans (id, code, name, price_minor, currency, vat_rate_bps,
                   included_seats, included_branches, included_jobs_monthly,
                   storage_soft_bytes, deliveries_soft_monthly, active, sort_order,
                   created_at, updated_at, version)
SELECT X'01970000000070008000000000000002', 'GROWTH', 'Growth', 44900, 'AED', 500,
       25, 5, 1000, 53687091200, 2500, TRUE, 2,
       UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0
WHERE NOT EXISTS (SELECT 1 FROM plans WHERE code = 'GROWTH');

INSERT INTO plans (id, code, name, price_minor, currency, vat_rate_bps,
                   included_seats, included_branches, included_jobs_monthly,
                   storage_soft_bytes, deliveries_soft_monthly, active, sort_order,
                   created_at, updated_at, version)
SELECT X'01970000000070008000000000000003', 'ENTERPRISE', 'Enterprise', 149900, 'AED', 500,
       100, 999, 5000, 268435456000, 10000, TRUE, 3,
       UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0
WHERE NOT EXISTS (SELECT 1 FROM plans WHERE code = 'ENTERPRISE');

-- §M rollout backfill: existing organisations start the same 14-day Starter
-- trial the org-create hook starts (decision #1: dev/seed data only, no prod
-- data). The trial is the first period, so period_end = trial_ends_at.
INSERT INTO subscriptions (id, organisation_id, plan_id, status,
                           current_period_start, current_period_end,
                           trial_ends_at, grace_ends_at, provider, gateway_ref,
                           created_at, updated_at, version)
SELECT UUID_TO_BIN(UUID(), 1), o.id, p.id, 'TRIALING',
       UTC_TIMESTAMP(6), DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 14 DAY),
       DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 14 DAY), NULL, 'MANUAL', NULL,
       UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0
FROM organisations o
JOIN plans p ON p.code = 'STARTER'
WHERE NOT EXISTS (SELECT 1 FROM subscriptions s WHERE s.organisation_id = o.id);

INSERT INTO subscription_events (id, subscription_id, event_type, payload_json, occurred_at)
SELECT UUID_TO_BIN(UUID(), 1), s.id, 'SUBSCRIPTION_STARTED',
       JSON_OBJECT('planCode', p.code, 'status', s.status, 'source', 'M3-01-backfill'),
       UTC_TIMESTAMP(6)
FROM subscriptions s
JOIN plans p ON p.id = s.plan_id;
