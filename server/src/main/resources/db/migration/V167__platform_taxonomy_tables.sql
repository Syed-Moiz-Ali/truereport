-- M2-03: clean platform taxonomy tables for reasons/equipment/dropdowns.
-- FIXES.2 pre-task: the legacy entities MasterReason, Equipment,
-- MasterDropdown, MasterDropdownValue (+ BaseEntity) were read in full and the
-- DDL below mirrors their mapped columns EXACTLY:
--   id BINARY(16) NOT NULL, code VARCHAR(60) NOT NULL, status VARCHAR(32) NOT NULL,
--   sort_order INT NOT NULL, created_at/updated_at DATETIME(6) NOT NULL,
--   version INT NOT NULL DEFAULT 0; dropdown values add
--   dropdown_id BINARY(16) NOT NULL. Same unique/check/FK constraints as V4.
-- Ids are copied unchanged so localized_content entity ids stay valid.
--
-- Backfill copies every legacy row. After cutover no code writes the legacy
-- tables (master_reasons, equipment, master_dropdowns, master_dropdown_values):
-- they stay in place, frozen read-only, and are dropped in M6. localized_content
-- remains the legacy text store until M4 (documented in MasterContentService).
--
-- Rollback: revert the code and drop the four platform_* tables; the legacy
-- tables are untouched. Rows created after cutover would be lost on rollback.

CREATE TABLE platform_reasons (
    id BINARY(16) NOT NULL,
    code VARCHAR(60) NOT NULL,
    status VARCHAR(32) NOT NULL,
    sort_order INT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_reasons PRIMARY KEY (id),
    CONSTRAINT uq_platform_reason_code UNIQUE (code),
    CONSTRAINT ck_platform_reason_status CHECK (status IN ('ACTIVE', 'RETIRED'))
);

CREATE TABLE platform_equipment (
    id BINARY(16) NOT NULL,
    code VARCHAR(60) NOT NULL,
    status VARCHAR(32) NOT NULL,
    sort_order INT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_equipment PRIMARY KEY (id),
    CONSTRAINT uq_platform_equipment_code UNIQUE (code),
    CONSTRAINT ck_platform_equipment_status CHECK (status IN ('ACTIVE', 'RETIRED'))
);

CREATE TABLE platform_dropdowns (
    id BINARY(16) NOT NULL,
    code VARCHAR(60) NOT NULL,
    status VARCHAR(32) NOT NULL,
    sort_order INT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_dropdowns PRIMARY KEY (id),
    CONSTRAINT uq_platform_dropdown_code UNIQUE (code),
    CONSTRAINT ck_platform_dropdown_status CHECK (status IN ('ACTIVE', 'RETIRED'))
);

CREATE TABLE platform_dropdown_values (
    id BINARY(16) NOT NULL,
    dropdown_id BINARY(16) NOT NULL,
    code VARCHAR(60) NOT NULL,
    status VARCHAR(32) NOT NULL,
    sort_order INT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_dropdown_values PRIMARY KEY (id),
    CONSTRAINT uq_platform_dropdown_value UNIQUE (dropdown_id, code),
    CONSTRAINT fk_platform_dropdown_value_dropdown FOREIGN KEY (dropdown_id)
        REFERENCES platform_dropdowns (id),
    CONSTRAINT ck_platform_dropdown_value_status CHECK (status IN ('ACTIVE', 'RETIRED'))
);

INSERT INTO platform_reasons (id, code, status, sort_order, created_at, updated_at, version)
SELECT id, code, status, sort_order, created_at, updated_at, version FROM master_reasons;

INSERT INTO platform_equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT id, code, status, sort_order, created_at, updated_at, version FROM equipment;

INSERT INTO platform_dropdowns (id, code, status, sort_order, created_at, updated_at, version)
SELECT id, code, status, sort_order, created_at, updated_at, version FROM master_dropdowns;

INSERT INTO platform_dropdown_values
    (id, dropdown_id, code, status, sort_order, created_at, updated_at, version)
SELECT id, dropdown_id, code, status, sort_order, created_at, updated_at, version
FROM master_dropdown_values;
