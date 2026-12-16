-- M1-04 expand: organisations schema (spec §D V160-V162 renumbered; max was V160).
-- Additive only: new tables + nullable refresh_tokens selection columns (used by M1-03).
-- org_backfill_report is the durable backfill audit; dropped/replaced at enforce (V164+).

CREATE TABLE organisations (
    id BINARY(16) NOT NULL,
    name VARCHAR(200) NOT NULL,
    slug VARCHAR(120) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    timezone VARCHAR(64) NOT NULL DEFAULT 'Asia/Dubai',
    contact_email VARCHAR(320) NULL,
    billing_email VARCHAR(320) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_organisations PRIMARY KEY (id),
    CONSTRAINT uq_organisations_slug UNIQUE (slug),
    CONSTRAINT ck_organisations_status CHECK (status IN ('ACTIVE', 'DISABLED'))
);

CREATE TABLE organisation_memberships (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    user_id BINARY(16) NOT NULL,
    org_role VARCHAR(32) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_organisation_memberships PRIMARY KEY (id),
    CONSTRAINT fk_org_memberships_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT fk_org_memberships_user FOREIGN KEY (user_id)
        REFERENCES users (id),
    CONSTRAINT uq_org_memberships_org_user UNIQUE (organisation_id, user_id),
    CONSTRAINT ck_org_memberships_role CHECK (org_role IN ('ORG_OWNER', 'ORG_ADMIN', 'AREA_MANAGER')),
    CONSTRAINT ck_org_memberships_status CHECK (status IN ('ACTIVE', 'DISABLED'))
);

CREATE INDEX ix_org_memberships_user_status
    ON organisation_memberships (user_id, status);

CREATE TABLE organisation_membership_branches (
    id BINARY(16) NOT NULL,
    organisation_membership_id BINARY(16) NOT NULL,
    workshop_id BINARY(16) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_org_membership_branches PRIMARY KEY (id),
    CONSTRAINT fk_org_membership_branches_membership FOREIGN KEY (organisation_membership_id)
        REFERENCES organisation_memberships (id),
    CONSTRAINT fk_org_membership_branches_workshop FOREIGN KEY (workshop_id)
        REFERENCES workshops (id),
    CONSTRAINT uq_org_membership_branches_pair UNIQUE (organisation_membership_id, workshop_id)
);

ALTER TABLE refresh_tokens
    ADD COLUMN organisation_id BINARY(16) NULL,
    ADD COLUMN workshop_id BINARY(16) NULL,
    ADD COLUMN scope VARCHAR(16) NULL,
    ADD CONSTRAINT fk_refresh_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    ADD CONSTRAINT fk_refresh_workshop FOREIGN KEY (workshop_id)
        REFERENCES workshops (id);

CREATE TABLE org_backfill_report (
    organisation_id BINARY(16) NOT NULL,
    workshop_id BINARY(16) NOT NULL,
    name VARCHAR(200) NOT NULL,
    slug VARCHAR(120) NOT NULL,
    status VARCHAR(32) NOT NULL,
    owner_user_id BINARY(16) NULL,
    owner_email VARCHAR(320) NULL,
    timezone VARCHAR(64) NOT NULL,
    contact_email VARCHAR(320) NULL,
    warnings VARCHAR(2000) NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT pk_org_backfill_report PRIMARY KEY (organisation_id),
    CONSTRAINT uq_org_backfill_report_workshop UNIQUE (workshop_id)
);
