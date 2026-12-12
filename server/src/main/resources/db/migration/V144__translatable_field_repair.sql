-- Repair: translatable_field was found empty on a live database (all rows
-- missing), which makes content backfill/generate a no-op (enqueued=0,
-- skipped=0) while the review summary still reports targets from the source
-- tables. V129 seeds the registry once; this re-inserts any missing row
-- idempotently so existing and future databases self-heal.
--
-- Verification:
--   SELECT COUNT(*) FROM translatable_field; --> 17 (16 + UI_MESSAGE)

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'CATEGORY', 'name', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'CATEGORY' AND field_name = 'name'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'CATEGORY', 'description', 1000, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'CATEGORY' AND field_name = 'description'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'ITEM', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'ITEM' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'ITEM', 'instruction', 2000, NULL, TRUE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'ITEM' AND field_name = 'instruction'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'ITEM', 'standardSpec', 1000, NULL, TRUE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'ITEM' AND field_name = 'standardSpec'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'OPTION_SET', 'name', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'OPTION_SET' AND field_name = 'name'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'OPTION_SET', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'OPTION_SET' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'OPTION_VALUE', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'OPTION_VALUE' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'TEMPLATE', 'name', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'TEMPLATE' AND field_name = 'name'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'TEMPLATE', 'description', 2000, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'TEMPLATE' AND field_name = 'description'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'REASON', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'REASON' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'EQUIPMENT', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'EQUIPMENT' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'DROPDOWN', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'DROPDOWN' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'DROPDOWN_VALUE', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'DROPDOWN_VALUE' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'DOCUMENT_TYPE', 'name', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'DOCUMENT_TYPE' AND field_name = 'name'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'ISSUE_FIELD', 'label', 200, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'ISSUE_FIELD' AND field_name = 'label'
);

INSERT INTO translatable_field
    (entity_type, field_name, max_length, protect_patterns, safety_critical, enabled)
SELECT 'UI_MESSAGE', 'value', 4000, NULL, FALSE, TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM translatable_field
    WHERE entity_type = 'UI_MESSAGE' AND field_name = 'value'
);
