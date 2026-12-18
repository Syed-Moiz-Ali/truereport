-- C4-01: field-role metadata replaces magic field codes.
--
-- Expand only: the column is nullable and the code dual-reads the role first,
-- then the legacy code mapping below. Rollback (forward-only repo): drop the
-- column; nothing else depends on it and code falls back to the legacy codes.
--
-- Backfill mapping (mirrored by FieldRole.legacyCodeMapping in Java):
--   ISSUE_TYPE  -> ISSUE_TYPE
--   LOCATION    -> LOCATION
--   COMPONENT   -> COMPONENT
--   CONDITION   -> CONDITION
--   CAUSE       -> CAUSE
--   SEVERITY    -> SEVERITY
--   MEASUREMENT -> MEASUREMENT
--   ACTION      -> CORRECTIVE
--   URGENCY     -> URGENCY
--   DTC_COUNT   -> DTC_COUNT
--   DTC_CODE    -> DTC_CODE
-- Every other code keeps field_role NULL (custom content, no role).

ALTER TABLE platform_issue_fields ADD COLUMN field_role VARCHAR(40) NULL;

UPDATE platform_issue_fields
SET field_role = CASE UPPER(TRIM(field_code))
        WHEN 'ISSUE_TYPE' THEN 'ISSUE_TYPE'
        WHEN 'LOCATION' THEN 'LOCATION'
        WHEN 'COMPONENT' THEN 'COMPONENT'
        WHEN 'CONDITION' THEN 'CONDITION'
        WHEN 'CAUSE' THEN 'CAUSE'
        WHEN 'SEVERITY' THEN 'SEVERITY'
        WHEN 'MEASUREMENT' THEN 'MEASUREMENT'
        WHEN 'ACTION' THEN 'CORRECTIVE'
        WHEN 'URGENCY' THEN 'URGENCY'
        WHEN 'DTC_COUNT' THEN 'DTC_COUNT'
        WHEN 'DTC_CODE' THEN 'DTC_CODE'
    END
WHERE field_role IS NULL
  AND UPPER(TRIM(field_code)) IN (
        'ISSUE_TYPE', 'LOCATION', 'COMPONENT', 'CONDITION', 'CAUSE', 'SEVERITY',
        'MEASUREMENT', 'ACTION', 'URGENCY', 'DTC_COUNT', 'DTC_CODE');
