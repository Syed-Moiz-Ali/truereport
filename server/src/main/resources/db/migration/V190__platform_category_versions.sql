-- C1-01: category edits become draft revisions instead of live-row mutations.
-- Mirrors platform_item_versions: one DRAFT revision per category at a time
-- (enforced by the service, like items), ACTIVE = the revision whose values
-- are currently promoted into platform_categories, RETIRED = superseded.
-- Rollback: forward-only; the table is additive and platform_categories keeps
-- serving reads without it (drop the table only after discarding draft
-- content_translation rows keyed by revision ids).

CREATE TABLE platform_category_versions (
    id VARCHAR(36) NOT NULL,
    category_id VARCHAR(36) NOT NULL,
    version_no INT NOT NULL,
    status VARCHAR(20) NOT NULL,
    name VARCHAR(200) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    published_at DATETIME(6) NULL,
    published_by VARCHAR(36) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_category_versions PRIMARY KEY (id),
    CONSTRAINT uq_platform_category_version UNIQUE (category_id, version_no),
    CONSTRAINT ck_platform_category_version_status
        CHECK (status IN ('DRAFT', 'ACTIVE', 'RETIRED')),
    CONSTRAINT fk_platform_category_versions_category
        FOREIGN KEY (category_id) REFERENCES platform_categories (id)
);

CREATE INDEX ix_platform_category_versions_category
    ON platform_category_versions (category_id, status, version_no);
