-- L5-01: platform_languages is now the only language registry. The static
-- i18n/languages.json manifest (and StaticLanguageSync that inserted its codes
-- at startup) was removed, so the four bundled languages are seeded here.
-- Idempotent: existing rows (including the dormant 'de' row) are never touched.

INSERT INTO platform_languages
    (code, native_name, direction, active, is_default, sort_order, status,
     created_at, updated_at, version)
SELECT 'es', 'Español', 'ltr', TRUE, FALSE, 2, 'LIVE',
       CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM platform_languages WHERE code = 'es');

INSERT INTO platform_languages
    (code, native_name, direction, active, is_default, sort_order, status,
     created_at, updated_at, version)
SELECT 'fr', 'Français', 'ltr', TRUE, FALSE, 3, 'LIVE',
       CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM platform_languages WHERE code = 'fr');

INSERT INTO platform_languages
    (code, native_name, direction, active, is_default, sort_order, status,
     created_at, updated_at, version)
SELECT 'ar', 'العربية', 'rtl', TRUE, FALSE, 4, 'LIVE',
       CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM platform_languages WHERE code = 'ar');
