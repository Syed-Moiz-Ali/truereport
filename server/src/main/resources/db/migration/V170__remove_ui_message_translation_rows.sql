-- L5-01: remove the retired interface-text translation data. UI strings now
-- ship bundled in the Flutter apps (ARB), so the UI_MESSAGE entity type no
-- longer exists in the translation engine. Business content rows are untouched.
--
-- Exported before deletion to
-- docs/qa/loc-simplification/exports/l5-final/db-ui-messages.sql
-- (content_translation UI_MESSAGE 18,810 rows, translatable_field 1 row,
-- content_translation_job 18,919 rows on the dev baseline). Rollback =
-- restore that export on the pre-loc-simplification schema.

DELETE FROM content_translation_job WHERE entity_type = 'UI_MESSAGE';

DELETE FROM content_translation WHERE entity_type = 'UI_MESSAGE';

DELETE FROM translatable_field WHERE entity_type = 'UI_MESSAGE';
