-- C2-01: item-version config JSON -> relational authority (dual-read window).
-- Inventory (Q120 default; no C0-01 inventory document exists in the repo):
--   result_options_json -> platform_item_version_result_options (RELATIONAL:
--       consumed by technician execution and duplicates the RESULT option set)
--   reason_codes_json   -> platform_item_version_reason_codes   (RELATIONAL:
--       list of canonical platform_reasons codes)
--   equipment_ids_json  -> platform_item_version_equipment      (RELATIONAL:
--       list of canonical platform_equipment ids, mirrored as text)
--   severity_policy_json, applicability_json                    (KEPT: genuine
--       version payload with no relational consumer - JSON survivors until C7)
-- All JSON columns stay in place AND stay written (dual-write) until C7; reads
-- prefer these tables and fall back to the JSON column when a version has no
-- rows. Codes/ids are stored as text exactly as the JSON carries them: the
-- taxonomy ids are BINARY(16) elsewhere and legacy payloads may reference
-- retired or absent rows, so no FK to the taxonomy is added (the service
-- validates new writes) - that keeps the backfill an exact row-for-row mirror.
-- Rollback: forward-only; the three tables are additive and every read keeps
-- its JSON fallback, so reverting the code loses nothing. Drop the tables only
-- after C7 removes the JSON columns.

CREATE TABLE platform_item_version_result_options (
    item_version_id VARCHAR(36) NOT NULL,
    result_code VARCHAR(40) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_item_version_result_options
        PRIMARY KEY (item_version_id, result_code),
    CONSTRAINT fk_platform_item_version_result_options_version
        FOREIGN KEY (item_version_id) REFERENCES platform_item_versions (id)
);

CREATE TABLE platform_item_version_reason_codes (
    item_version_id VARCHAR(36) NOT NULL,
    reason_code VARCHAR(60) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_item_version_reason_codes
        PRIMARY KEY (item_version_id, reason_code),
    CONSTRAINT fk_platform_item_version_reason_codes_version
        FOREIGN KEY (item_version_id) REFERENCES platform_item_versions (id)
);

CREATE TABLE platform_item_version_equipment (
    item_version_id VARCHAR(36) NOT NULL,
    equipment_id VARCHAR(36) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_platform_item_version_equipment
        PRIMARY KEY (item_version_id, equipment_id),
    CONSTRAINT fk_platform_item_version_equipment_version
        FOREIGN KEY (item_version_id) REFERENCES platform_item_versions (id)
);

-- Backfill: one row per JSON array entry, sort_order = 0-based first array position.
-- Duplicate entries collapse onto the primary key (MIN keeps the first index);
-- invalid/NULL JSON contributes nothing and the JSON column stays untouched.
INSERT INTO platform_item_version_result_options (item_version_id, result_code, sort_order)
SELECT v.id, jt.result_code, MIN(jt.idx) - 1
FROM platform_item_versions v,
     JSON_TABLE(
         IF(JSON_VALID(v.result_options_json), v.result_options_json, JSON_ARRAY()),
         '$[*]' COLUMNS (
             idx FOR ORDINALITY,
             result_code VARCHAR(40) PATH '$'
         )
     ) jt
WHERE jt.result_code IS NOT NULL AND jt.result_code <> ''
GROUP BY v.id, jt.result_code;

INSERT INTO platform_item_version_reason_codes (item_version_id, reason_code, sort_order)
SELECT v.id, jt.reason_code, MIN(jt.idx) - 1
FROM platform_item_versions v,
     JSON_TABLE(
         IF(JSON_VALID(v.reason_codes_json), v.reason_codes_json, JSON_ARRAY()),
         '$[*]' COLUMNS (
             idx FOR ORDINALITY,
             reason_code VARCHAR(60) PATH '$'
         )
     ) jt
WHERE jt.reason_code IS NOT NULL AND jt.reason_code <> ''
GROUP BY v.id, jt.reason_code;

INSERT INTO platform_item_version_equipment (item_version_id, equipment_id, sort_order)
SELECT v.id, jt.equipment_id, MIN(jt.idx) - 1
FROM platform_item_versions v,
     JSON_TABLE(
         IF(JSON_VALID(v.equipment_ids_json), v.equipment_ids_json, JSON_ARRAY()),
         '$[*]' COLUMNS (
             idx FOR ORDINALITY,
             equipment_id VARCHAR(36) PATH '$'
         )
     ) jt
WHERE jt.equipment_id IS NOT NULL AND jt.equipment_id <> ''
GROUP BY v.id, jt.equipment_id;
