-- J12 Phase 2: Add optional ACTION and URGENCY select fields to all published seeded item versions.
INSERT INTO platform_issue_fields (
    id,
    item_version_id,
    field_code,
    label,
    input_type,
    option_set_id,
    unit_set_id,
    is_required,
    required_for_statuses_json,
    min_value,
    max_value,
    decimal_places,
    depends_on_field_code,
    depends_on_value_code,
    allow_multiple,
    allow_free_text,
    sort_order,
    created_at,
    updated_at
)
SELECT
    UUID(),
    v.id,
    'ACTION',
    'Recommended Action',
    'SELECT',
    os.id,
    NULL,
    FALSE,
    NULL,
    NULL,
    NULL,
    0,
    NULL,
    NULL,
    FALSE,
    FALSE,
    6,
    UTC_TIMESTAMP(6),
    UTC_TIMESTAMP(6)
FROM platform_item_versions v
JOIN platform_option_sets os ON os.code = 'ACTION'
WHERE v.status = 'PUBLISHED'
  AND NOT EXISTS (
      SELECT 1
      FROM platform_issue_fields f
      WHERE f.item_version_id = v.id
        AND f.field_code = 'ACTION'
  );

INSERT INTO platform_issue_fields (
    id,
    item_version_id,
    field_code,
    label,
    input_type,
    option_set_id,
    unit_set_id,
    is_required,
    required_for_statuses_json,
    min_value,
    max_value,
    decimal_places,
    depends_on_field_code,
    depends_on_value_code,
    allow_multiple,
    allow_free_text,
    sort_order,
    created_at,
    updated_at
)
SELECT
    UUID(),
    v.id,
    'URGENCY',
    'Urgency',
    'SELECT',
    os.id,
    NULL,
    FALSE,
    NULL,
    NULL,
    NULL,
    0,
    NULL,
    NULL,
    FALSE,
    FALSE,
    7,
    UTC_TIMESTAMP(6),
    UTC_TIMESTAMP(6)
FROM platform_item_versions v
JOIN platform_option_sets os ON os.code = 'URGENCY'
WHERE v.status = 'PUBLISHED'
  AND NOT EXISTS (
      SELECT 1
      FROM platform_issue_fields f
      WHERE f.item_version_id = v.id
        AND f.field_code = 'URGENCY'
  );
