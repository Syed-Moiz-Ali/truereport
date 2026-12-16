# L5-01 legacy UI-message export (before removal)

Created 2026-12-16 on branch `feat/l5-01-legacy-localization-removal` (off
`main@ab340121`) as the preservation step of card L5-01. The legacy
localization system (server UI-message manifest/bundle API, language registry
writers, interface-text review scope, platform Languages module) is removed in
the same branch; this folder is the restore source.

## Contents

| File | What it is |
|---|---|
| `catalog-manifest.json` | Regenerated sha256 + byte size + key count of the 18 catalog files (16 UI bundles under `server/src/main/resources/i18n/<ns>/<locale>.json`, plus `languages.json` and `schema.json`), with branch/HEAD recorded. The 16 bundles stay in git after L5-01 (the reference module still reads English labels); `languages.json` and `schema.json` are deleted, so this manifest is their only checksum record. |
| `db-ui-messages.sql` | Read-only JDBC export (mysqldump-style `INSERT`s) of exactly the legacy UI-message data: `content_translation` rows with `entity_type='UI_MESSAGE'`, the matching `translatable_field` row, `content_translation_job` rows with `entity_type='UI_MESSAGE'`, all `platform_languages` rows and all `platform_translations` rows. |

No user, membership, job, report or customer table was read. The SQL export
contains the `reviewed_by` user ids that the translation rows already carry
(ids only, no names or contact data).

## Row counts

Exported (before deletion):

| Table | UI-message scope | Whole table |
|---|---:|---:|
| `content_translation` | 18,810 | 20,905 |
| `content_translation_job` | 18,919 | 37,679 |
| `translatable_field` | 1 | 17 |
| `platform_languages` | 8 (all rows exported) | 8 |
| `platform_translations` | 8 (all rows exported) | 8 |

After `V170__remove_ui_message_translation_rows.sql` applied to the local dev
database: `content_translation` UI_MESSAGE 0 (2,101 rows total at that
snapshot, all business content), `content_translation_job` UI_MESSAGE 0
(18,999 total), `translatable_field` UI_MESSAGE 0 (16 total). `platform_languages` and
`platform_translations` are unchanged (8 and 8): the language rows are kept as
the content-language registry (including the dormant `de` row, Q110) and
`platform_translations` remains the precursor overlay used by dynamic content
translation.

## Restore procedure

1. Check out the baseline tag `pre-loc-simplification` (`559b9e44`) and let the
   schema migrate up to the point before L5, or recreate the four tables from
   the migrations.
2. `mysql --default-character-set=utf8mb4 -u <user> -p <db> < db-ui-messages.sql`
   (the file starts with `SET NAMES utf8mb4;`; rows are plain `INSERT`s and
   re-importing into a populated table needs the matching rows deleted first).
3. For the deleted registry files restore `languages.json` / `schema.json` from
   the tag; the 16 bundles never left git.
4. Deploy the matching pre-L5 server build (tag `pre-loc-simplification` is the
   documented rollback point of the L5 phase).

## Not covered

The compose volume `truereport-i18n` (`deploy/docker-compose.yml` before L5)
cannot be inspected from this host - no Docker CLI is available. If it holds
runtime-written catalogs, they are equivalent to the rows exported above (the
catalog writers wrote exactly the reviewed `content_translation` rows) plus the
repo bundles; the L0 tag remains the authoritative rollback for those files.
