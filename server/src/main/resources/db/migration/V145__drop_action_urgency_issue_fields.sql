-- Recommended Action and Urgency were never surfaced in the public report or
-- the workshop review, and their SEVERITY = MODERATE dependency contradicted
-- the attention=minor / defect=major severity split (they were required for
-- both verdicts but only rendered for MODERATE, so some saves were rejected).
-- Drop the fields, their option links, translations and captured values.

DELETE pt
FROM platform_translations pt
JOIN platform_issue_fields f ON f.id = pt.entity_id
WHERE pt.entity_type = 'ISSUE_FIELD'
  AND f.field_code IN ('ACTION', 'URGENCY');

DELETE fo
FROM platform_issue_field_options fo
JOIN platform_issue_fields f ON f.id = fo.issue_field_id
WHERE f.field_code IN ('ACTION', 'URGENCY');

DELETE FROM platform_issue_fields
WHERE field_code IN ('ACTION', 'URGENCY');

DELETE FROM platform_assessment_issue_values
WHERE field_code IN ('ACTION', 'URGENCY');

-- Verification (expect 0):
--   SELECT COUNT(*) FROM platform_issue_fields
--   WHERE field_code IN ('ACTION', 'URGENCY');
