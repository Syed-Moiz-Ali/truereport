-- M3-03: manual invoicing + VAT + PDF (spec M3-billing.md §D V172/V173 rows,
-- renumbered to V175: repo max was V174 at implementation start,
-- AGENT-PLAYBOOK §c).
-- Money is AED minor units (fils) end to end (decision #2); VAT 5% = 500 bps.
-- Manual-invoicing ledger designed as future subscription state (decision T6):
-- payment_records is the ledger, invoices.gateway_ref is the gateway seam.
--
-- Rollback: forward-only repo (T5). The migration is additive (five new
-- tables, no existing column touched); a rollback before release is dropping
-- the five tables - that loses only invoice/ledger rows, which the manual
-- ledger can re-issue. Never edit this file once applied.

-- number is NULL while DRAFT: §F allocates it at issue (INV-YYYY-NNNNNN from
-- invoice_sequences). MySQL UNIQUE allows many NULLs, so DRAFTs never collide
-- and an issued number is never reused - VOID keeps it (§G.7).
CREATE TABLE invoices (
    id BINARY(16) NOT NULL,
    number VARCHAR(32) NULL,
    organisation_id BINARY(16) NOT NULL,
    subscription_id BINARY(16) NOT NULL,
    status VARCHAR(16) NOT NULL,
    subtotal_minor BIGINT NOT NULL,
    vat_rate_bps INT NOT NULL,
    vat_minor BIGINT NOT NULL,
    total_minor BIGINT NOT NULL,
    currency VARCHAR(3) NOT NULL DEFAULT 'AED',
    buyer_name VARCHAR(200) NOT NULL,
    buyer_trn VARCHAR(15) NULL,
    seller_name VARCHAR(200) NOT NULL,
    seller_trn VARCHAR(15) NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    issued_at DATETIME(6) NULL,
    due_at DATETIME(6) NULL,
    paid_at DATETIME(6) NULL,
    gateway_ref VARCHAR(120) NULL,
    created_by BINARY(16) NULL,
    notes VARCHAR(500) NULL,
    voided_at DATETIME(6) NULL,
    void_reason VARCHAR(255) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_invoices PRIMARY KEY (id),
    CONSTRAINT uq_invoices_number UNIQUE (number),
    CONSTRAINT fk_invoices_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT fk_invoices_subscription FOREIGN KEY (subscription_id)
        REFERENCES subscriptions (id),
    CONSTRAINT ck_invoices_status CHECK (
        status IN ('DRAFT', 'ISSUED', 'PAID', 'VOID'))
);

CREATE INDEX ix_invoices_organisation_period ON invoices (organisation_id, period_start);
CREATE INDEX ix_invoices_status ON invoices (status);

CREATE TABLE invoice_lines (
    id BINARY(16) NOT NULL,
    invoice_id BINARY(16) NOT NULL,
    description VARCHAR(255) NOT NULL,
    quantity INT NOT NULL,
    unit_amount_minor BIGINT NOT NULL,
    line_total_minor BIGINT NOT NULL,
    kind VARCHAR(16) NOT NULL,
    CONSTRAINT pk_invoice_lines PRIMARY KEY (id),
    CONSTRAINT fk_invoice_lines_invoice FOREIGN KEY (invoice_id)
        REFERENCES invoices (id),
    CONSTRAINT ck_invoice_lines_kind CHECK (kind IN ('PLAN', 'OVERAGE', 'ADJUSTMENT'))
);

CREATE INDEX ix_invoice_lines_invoice ON invoice_lines (invoice_id);

-- Per-calendar-year sequence (§G.7). Allocated inside the issue transaction
-- with SELECT ... FOR UPDATE on this row (J: lock-tx, no reuse on VOID).
CREATE TABLE invoice_sequences (
    year INT NOT NULL,
    last_number INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_invoice_sequences PRIMARY KEY (year)
);

-- Manual ledger (decision T6): one row per recorded payment, never mutated.
-- method CARD_GATEWAY is reserved for the gateway card (M3-08/M5-08).
CREATE TABLE payment_records (
    id BINARY(16) NOT NULL,
    invoice_id BINARY(16) NOT NULL,
    amount_minor BIGINT NOT NULL,
    method VARCHAR(24) NOT NULL,
    reference VARCHAR(120) NULL,
    recorded_by BINARY(16) NULL,
    recorded_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_payment_records PRIMARY KEY (id),
    CONSTRAINT fk_payment_records_invoice FOREIGN KEY (invoice_id)
        REFERENCES invoices (id),
    CONSTRAINT ck_payment_records_method CHECK (
        method IN ('MANUAL_TRANSFER', 'CASH', 'CARD_GATEWAY'))
);

CREATE INDEX ix_payment_records_invoice ON payment_records (invoice_id);
