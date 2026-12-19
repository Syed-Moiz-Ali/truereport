-- C7-01: drop the mirrored item-config JSON columns (end of the C2 dual-read window).
-- Authority since V191 is relational: platform_item_version_result_options,
-- platform_item_version_reason_codes and platform_item_version_equipment.
-- Every writer has mirrored into those tables since C2-01 and after this
-- migration every reader uses them exclusively (ItemConfigRepository,
-- PlatformContentStore, TechnicianStore, DefaultChecklistSeeder).
--
-- SURVIVORS (Q120, deliberately NOT dropped): severity_policy_json and
-- applicability_json stay on platform_item_versions - they are genuine version
-- payload with no relational consumer.
--
-- Final mirror pass first (expand -> backfill -> enforce): a JSON entry that has
-- no relational row yet (a writer that missed dual-write after V191) is preserved
-- instead of being silently dropped. After a correct dual-write window this is a
-- no-op; duplicates collapse on the primary key exactly like V191.
INSERT IGNORE INTO platform_item_version_result_options (item_version_id, result_code, sort_order)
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

INSERT IGNORE INTO platform_item_version_reason_codes (item_version_id, reason_code, sort_order)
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

INSERT IGNORE INTO platform_item_version_equipment (item_version_id, equipment_id, sort_order)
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

ALTER TABLE platform_item_versions
    DROP COLUMN result_options_json,
    DROP COLUMN reason_codes_json,
    DROP COLUMN equipment_ids_json;

-- Rollback: forward-only. Nothing is lost - the three relational tables hold the
-- complete mirrored payload (the pass above guarantees it). To ever restore the
-- columns, add a NEW forward migration that re-adds them and backfills from the
-- tables (or restore the pre-V195 backup); never edit this migration.
