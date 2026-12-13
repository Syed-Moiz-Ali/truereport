-- FIX.1 / A2-NEW-03: German was LIVE while its UI bundles are ~99.8%
-- identical to English (effectively untranslated). Demote to SETUP so it
-- disappears from live language pickers until real translations exist and
-- the go-live readiness gate (TranslationReviewGate.assertLanguageReady)
-- passes. StaticLanguageSync only refreshes metadata for existing rows,
-- so this status survives restarts.
UPDATE platform_languages
SET status = 'SETUP', active = FALSE,
    updated_at = CURRENT_TIMESTAMP, version = version + 1
WHERE code = 'de' AND status = 'LIVE';
