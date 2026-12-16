# L5-01 - Legacy localization removal (2026-12-16)

Branch `feat/l5-01-legacy-localization-removal` (off `main@ab340121`), baseline
tag `pre-loc-simplification` (`559b9e44`). Founder approval to complete L5/L6
now (2026-12-16, `00-decisions.md`), overriding the post-pilot soak.
Rollback point of this phase: the L0 tag.

## 1. Export first (nothing deleted before it existed)

`docs/qa/loc-simplification/exports/l5-final/` (see its `README.md`):

| Artifact | Content |
|---|---|
| `catalog-manifest.json` | Regenerated sha256/bytes/key count for the 18 catalog files (16 bundles + `languages.json` + `schema.json`) at branch HEAD. Bundles stay in git; the two registry files do not. |
| `db-ui-messages.sql` | Read-only JDBC export: `content_translation` UI_MESSAGE rows + the UI_MESSAGE `translatable_field` row + `content_translation_job` UI_MESSAGE rows + all `platform_languages` and `platform_translations` rows (no user table read, no PII). |
| `README.md` | What was exported, row counts, restore procedure, volume limitation. |

Exported row counts (dev DB, before deletion): `content_translation`
UI_MESSAGE **18,810** (of 20,905), `content_translation_job` UI_MESSAGE
**18,919** (of 37,679), `translatable_field` UI_MESSAGE **1** (of 17),
`platform_languages` **8**, `platform_translations` **8**.

The compose volume `truereport-i18n` cannot be inspected from this host (no
Docker CLI); it only ever held what the exported rows + repo bundles contain,
and the L0 tag stays the authoritative rollback.

## 2. Kill list (file -> consumer files at HEAD -> now)

Consumer count = files referencing the symbol (`git grep -l` at `HEAD`, all
languages) -> files referencing it after this branch (0 = grep-zero).

### Server (static UI-message pipeline)

| Removed | Files@HEAD | Now |
|---|---:|---:|
| `uimessages/PlatformUiMessageCatalog.java` | 14 | 0 |
| `uimessages/UiMessageService.java` | 4 | 0 |
| `uimessages/UiMessageSourceCatalog.java` | 3 | 0 |
| `uimessages/StaticLanguageSync.java` | 4 | 0 |
| `uimessages/LanguageRegistryWriter.java` | 4 | 0 |
| `uimessages/UiMessageTranslationWriter.java` | 2 | 0 |
| `uimessages/api/UiMessageController.java` (+ DTOs, package-info) | 1 | 0 |
| `localization/LanguageReadinessService.java` | 2 | 0 |
| `localization/WellKnownLanguages.java` | 4 | 0 |
| `shared/i18n/ContentReviewListener.java` | 3 | 0 |
| `i18n/languages.json`, `i18n/schema.json` | (registry only) | deleted |

Also removed: the four `server/src/test/java/com/truereport/uimessages/*`
suites, `ArabicUiRegistryTest`, `LanguageGoLiveGateTest`, the UI-message
`permitAll` matchers in `SecurityConfig`, `UI_MESSAGES_DIR` (application.yml,
application-prod.yml, Dockerfile, compose, personal-server env example/README),
the `uimessages` mutation scope in `nightly.yml`, and the ui-message manifest
check in `tools/e2e/tests/report_consumers.spec.ts`.

### Client (`packages/l10n`)

| Removed | Files@HEAD | Now |
|---|---:|---:|
| `ui_message_manifest.dart` | 7 | 0 |
| `ui_message_catalog.dart` | 3 | 0 |
| `ui_message_controller.dart` | 3 | 0 |
| `ui_message_api.dart` | 2 | 0 |
| `ui_message_cache.dart` | 2 | 0 |
| `ui_message_gate.dart` | 2 | 0 |
| `backend_language_selector.dart` | 1 | 0 |
| `ui_directionality.dart` | 1 | 0 |

`UiMessageClients` (the client id constants every app still uses) moved into
`ui_message_key.dart`; nothing else was re-exported.

### Platform app (Languages module + interface-text desk)

| Removed | Files@HEAD | Now (platform app) |
|---|---:|---:|
| `LanguagesPage` (+ add dialog, failure copy, 12 goldens, 2 suites) | 5 | 0 |
| `platformLanguagesProvider` | 7 | 0 |
| `languageCatalogProvider` | 5 | 0 |
| `appCoverageProvider` | 4 | 0 |
| `readinessProvider` | 5 | 0 |
| `translationCoverageProvider` | 5 | 0 |
| `platformUiManifestProvider` (and `platformUiReady`/`platformUiDefaultLanguage`) | 4 | 0 |
| desk `scope=ui` / `UI_MESSAGE` mode, scope tab bar, UI filter option | - | 0 (`interfaceTextScopeType` deleted) |

`manual_translation_models.dart` survived (content/inline tabs use it) and
moved from `features/languages/` to `features/localization/`.

## 3. Keep list (deliberately untouched)

- `packages/l10n`: `ui_message_key.dart` (+ `UiMessageClients`), `keys/*`
  generated key classes, `ui_strings.dart` (`UiStrings`, `UiStringsScope`,
  `fromBundled`), `bundled_locale.dart`, `bidi_format.dart` (used by the
  workshop formatters), `remote_english.dart` (local English map used only by
  tests and the UI gallery now), generated ARB classes and the 16 ARB files.
- Server: the whole dynamic-content translation system (`ContentTranslation*`,
  `TranslationGate`/`TranslationReviewGate`, worker, glossary, `platform_*`
  content tables), `/api/v1/i18n/me`, report/reset/delivery properties,
  `platform_languages` (content languages, dormant `de` row kept, Q110) and
  `platform_translations` (precursor overlay used by dynamic content).
- The 16 English JSON bundles under `server/src/main/resources/i18n/<ns>/`:
  they are no longer served to any client, but the reference taxonomy resolves
  English option labels from them through the new `reference/EnglishUiCatalog`
  (grep at HEAD: `ReferenceService`, `ReferenceSeeder` + tests). They are also
  the frozen source of the L1 ARB parity gates.

## 4. Server behaviour notes

- `LanguageCatalog` (content languages) is now loaded once from
  `platform_languages` (active LIVE rows) with the DB default; the JSON manifest
  is gone. `StaticLanguageSync`'s seeding role is replaced by
  `V169__seed_platform_languages.sql` (idempotent, never touches existing rows
  such as the dormant `de`).
- `PlatformLanguageController` keeps only content endpoints: `GET /coverage`,
  `GET /coverage?language=`, `PUT /translations`, `GET /languages/{code}/backlog`.
  Removed: languages list/catalog/create/retire/go-live/apps/readiness.
- Review flow: the `UI_MESSAGE` source catalog and the catalog-mirroring
  listener are gone; `ContentReviewService` no longer fans out to listeners and
  the `CONTENT` scope no longer needs to exclude UI rows (all remaining types
  are content). Governance's translation health check is content-only.
- Reference taxonomy keeps identical behaviour: `EnglishUiCatalog` reads the
  same English JSON files the deleted catalog read.

## 5. Database disposition

`V170__remove_ui_message_translation_rows.sql` deletes UI_MESSAGE rows from
`content_translation_job`, `content_translation` and `translatable_field`
(idempotent). Applied locally: UI_MESSAGE rows **18,810 -> 0**, jobs
**18,919 -> 0**, `translatable_field` UI_MESSAGE **1 -> 0**. The remaining
`content_translation` rows (2,101 at the snapshot, all business content) are
untouched. `platform_languages` (8 rows incl. dormant `de`) and
`platform_translations` (8 rows) are kept by design.

## 6. Verification

- `mvn -B verify` (secrets loaded from gitignored server/.env.local, never
  printed): **644 run / 0 failures / 0 errors / 12 skipped**, all coverage
  checks met, BUILD SUCCESS.
- `flutter analyze --fatal-infos` in `client/`: clean.
- `flutter test`: platform_admin_app **459**, workshop_admin_app **355**,
  technician_app **528**, packages/l10n **46** - all passed.
- `npm run gate`: PASS, 0 findings.
- `node tools/loc/convert_json_to_arb.mjs --check`: PASS (17 files match the
  frozen oracle - the 16 bundles are unchanged).
- `node tools/loc/generate_ui_bridge.mjs --check`: PASS (4,777 cases).

## 7. Goldens

Deliberate regeneration, every diff reviewed per screen: 24 translation-desk
goldens (scope tab bar removed) and 6 profile goldens (Languages row removed).
The 12 Languages-screen goldens were deleted with their screen. Failure
artifacts were never committed.

## 8. Remaining risks / notes

- Production DB cleanup runs with V170 on deploy; the SQL export is the
  restore source (no automated rollback of deleted data).
- `de` UI_MESSAGE rows (4,703 distinct keys) were part of the exported 18,810
  and are deleted; `de` was RETIRED/inactive (Q110) and never had a shipped
  catalog.
- `tools/qa/*.py` historical probe scripts still name the removed endpoints
  (audit tooling, not product code, not run by CI).
- Legacy language URLs (`/languages`, `/settings/languages`) now redirect to
  `/profile` instead of being deleted outright, matching the router's
  no-404-for-bookmarks policy; `/profile/languages` itself is gone.
