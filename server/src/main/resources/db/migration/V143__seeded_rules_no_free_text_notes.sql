-- FIX S2: seeded evidence rules demanded free-text notes while notes are
-- disallowed (allow_free_text_note = 0), making ATTENTION/DEFECT
-- unsubmittable (NOTES_NOT_ALLOWED vs NOTES_MIN_LENGTH).
-- Zero the note requirement on exactly those rows; custom items that
-- intentionally allow and require notes are untouched.
UPDATE platform_evidence_rules r
JOIN platform_item_versions v ON v.id = r.item_version_id
SET r.min_notes_chars = 0,
    r.updated_at = NOW()
WHERE r.min_notes_chars > 0
  AND v.allow_free_text_note = 0;

-- Verification (expect 60/60 on the seeded checklist, 0 others changed):
--   SELECT COUNT(*) FROM platform_evidence_rules WHERE min_notes_chars > 0;
--   --> 0 on a seeded database (custom note-requiring items keep theirs).
