# L6-01 readiness — full localization matrix (§13)

Status: L6-01 DONE (2026-12-16), branch `feat/l6-01-full-matrix-readiness`
(off `main@55b2064d`). Founder APPROVED completing L5/L6 on 2026-12-16.

This is the readiness record for the §13 testing matrix of
`docs/enterprise-plan/localization-simplification.md`. It is a verification card:
each matrix row is mapped to an existing test, or a missing test was added, or the
row is recorded as blocked. No product feature was rebuilt and no ARB was changed.

M6-11 boundary: the pen-test readiness pack is card **M6-11**, not this card.
L6-01 runs the regression matrix and records readiness only.

## 1. Matrix (§13 row → evidence)

Paths are repo-relative; `:NN` is the line of the test declaration.

| # | §13 row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 1 | Per-app login/all screens × 4 locales (widget/golden) | platform `client/apps/platform_admin_app/test/bundled_locale_test.dart:61` (en boot), `:75` (ar RTL), `:88` (fr), `:99` (es dashboard + fr workshops); workshop `client/apps/workshop_admin_app/test/bundled_locale_test.dart:97` (sign-in loop en/ar/es/fr), `:115` (es overview), `:133` (fr jobs); technician `client/apps/technician_app/test/bundled_locale_test.dart:346-384` (sign-in/bay/job-board loops over all 4); bridge `client/packages/l10n/test/ui_bridge_test.dart:82` (platform), `:190` (workshop), `:319` (technician) | COVERED |
| 2 | Startup airplane-mode (technician) | `client/apps/technician_app/test/bundled_locale_test.dart:317` — signed-in shell renders ARB strings with airplane connectivity, a throwing API and a fetcher that throws if ever called | COVERED |
| 3 | Language persistence + sync | `client/packages/l10n/test/bundled_locale_test.dart:82` (restore/persist), `:123` (sync best-effort, failure never blocks); platform `bundled_locale_test.dart:170`; workshop `bundled_locale_test.dart:190`; technician `bundled_locale_test.dart:534` | COVERED |
| 4 | Template create→translate→review→publish | `server/src/test/java/com/truereport/masterdata/TranslationPublishAggregationTest.java:115` (create-time ar/es rows PENDING_REVIEW, review queue sees them, aggregated 409, publish); `server/…/localization/TranslationGateCoverageTest.java:67` (L3-02 publish coverage gate); widget `client/apps/platform_admin_app/test/localization/inline_translation_tabs_test.dart:261` (+ review/badge/RTL cases `:312-432`) | COVERED |
| 5 | Workshop job create | `server/src/test/java/com/truereport/jobs/WorkshopJobAdminCoverageTest.java:234` (`createValidationStatusesAndIdempotency`) | COVERED |
| 6 | Technician online+offline execution+sync | `client/apps/technician_app/test/sync/sync_service_drain_test.dart:261` (clean drain: assessments first, evidence once), `:295` (forced conflict kept with both payloads, use-server drains), `:336` (interrupt after upload, retry resumes without duplicating); `client/apps/technician_app/test/sync/sync_page_test.dart:695` (offline disables sync), `:716` (replay after reconnect) | COVERED |
| 7 | Report generation in explicit language ≠ UI language | `server/…/reports/PublicReportCompletionTest.java:295` (requested es chrome while snapshot content stays en), `:320` (requested ar chrome flips RTL, stored hash kept); `server/…/reports/ReportServiceCoverageTest.java:269` (job `preferred_language=es` fills `content.language`); `server/…/reports/PublicReportPdfRenderTest.java:134` (PDF chrome follows the requested language); `server/…/reports/ReportLanguageCatalogTest.java:32` | COVERED |
| 8 | Arabic RTL layout goldens | 55 `*_rtl.png` golden assertions across the three apps (platform 19, workshop 19, technician 17), e.g. `client/apps/platform_admin_app/test/shell/platform_shell_shots_test.dart:106`, `client/apps/workshop_admin_app/test/shell/ws_shell_shots_test.dart:196`, `client/apps/technician_app/test/profile/profile_shots_test.dart:185` | COVERED |
| 9 | Date/number/currency formatting (intl from constant) | Date: `client/packages/l10n/test/bundled_locale_test.dart:54`. Number/currency: **added**, `client/packages/l10n/test/bundled_locale_test.dart:61` (round-trip per bundled code + AED currency per locale) | ADDED (was MISSING for number/currency) |
| 10 | Missing-key fallback (en) | `client/packages/l10n/test/arb_fallback_test.dart:26`; `client/packages/l10n/test/ui_bridge_test.dart:103`; workshop `bundled_locale_test.dart:150`; technician `bundled_locale_test.dart:479` | COVERED |
| 11 | Provider-failure queue behaviour | `server/…/shared/i18n/ContentTranslationWorkerGuardTest.java:140` (retryable provider error requeues with attempt counted); `server/…/shared/i18n/ContentTranslationWorkerBranchesTest.java:122` (provider unavailable → no claim, jobs stay queued), `:138` (429 pauses and requeues), `:157` (retry exhaustion marks failed) | COVERED |
| 12 | Preference migration (old stored pref → new) | `client/packages/l10n/test/bundled_locale_test.dart:107` (`ui_messages_<client>_selected_language` → `bundled_ui_language_<client>`, shared controller path exercised via platform_admin) | COVERED |
| 13 | Tenant subset isolation | `server/…/localization/OrganisationLanguageIntegrationTest.java:185` (update is tenant-scoped; invalid config changes nothing; org A vs org B rows independent); client filter `client/packages/l10n/test/bundled_locale_test.dart:160` + scope controller `:203` | COVERED |
| 14 | Responsive breakpoints | Existing shots at 390/1024/1440 across the three apps: 180 / 36 / 69 tracked golden images respectively (e.g. `shell_390_rtl`, `shell_1024_rtl`, dashboard 1440 sets) | COVERED |
| 15 | Playwright journeys on staging (M6/GAP-06 harness) | Harness exists: `tools/e2e/README.md` (report-consumers, app-shells, edges; integration runner). Staging environment does not exist yet: `M6-03` is TODO in PROGRESS.md | **BLOCKED-on-environment (M6-03)** |

Totals: **15 rows → 14 covered, 1 blocked, 0 failed.**
Of the 14 covered: 13 were already covered by existing suites; 1 (number/currency
formatting) was genuinely missing and got the smallest real test added.

Per-app suites re-run after the L5 removal on this branch (all green):
platform 459, workshop 355, technician 528, l10n 47.

## 2. Blocked rows

- **Playwright journeys on staging** — the staging environment is M6-03 (TODO), so
  there is nothing deployed to drive. The harness (`tools/e2e`) is present and the
  journeys are not marked passed. Re-run them when M6-03 lands.
- Note `tools/e2e/README.md` already documents one harness-level blocker: text
  input into Flutter canvas fields does not work through the semantics layer
  (`edges` specs are `test.fixme`); API-level edge proof lives in
  `docs/qa/demo-2026-12/fullflow/EDGES.md`. This is a harness limitation, not an
  L6 regression.

## 3. Migration / rollback drill

Hermetic apply-on-empty-DB is covered by
`server/src/test/java/com/truereport/jobs/MigrationIntegrityTest.java:84`
(`allMigrationsApplyToEmptyDatabaseAndValidateOnSecondPass`): it runs Flyway over
**both** locations (`db/migration` + `db/migration-mysql`) from zero to the current
max (all V160–V170 language migrations included), validates, and asserts the
second pass executes 0. It never silently passes when it cannot run: without
Docker and without `MIGRATION_TEST_PASSWORD` it assumption-skips (`:34-42`). On
this host Docker is absent, so it skips locally; its container path is the CI path
proven in the M0-09 session log (PR #1 CI run 49560632518, 2/2 run on the
hermetic MySQL container).

No dev database was dropped or restored in this card (explicit instruction). The
rollback is therefore documented, not executed:

## 4. Restore procedure (rollback = pre-loc-simplification tag + l5-final exports)

Full detail and the export inventory: `docs/qa/loc-simplification/exports/l5-final/README.md`.
Summary:

1. **Code/UI**: `git fetch --tags` then
   `git worktree add ../truereport-restore pre-loc-simplification`
   (annotated tag `pre-loc-simplification` → commit `559b9e44`, the L0 baseline).
   This tag is the documented rollback point of the L5 phase.
2. **Server build**: deploy the pre-L5 server build from that tag (the legacy
   UI-message manifest/bundle API, registry writers and Languages module exist only
   there).
3. **Database**: migrations are forward-only. Restore the pre-L5 schema from the
   pre-upgrade backup, or recreate the four affected tables from the tag's
   migrations, then re-import the exported rows:
   `mysql --default-character-set=utf8mb4 -u <user> -p <db> < docs/qa/loc-simplification/exports/l5-final/db-ui-messages.sql`
   (the file starts with `SET NAMES utf8mb4;`; rows are plain INSERTs, so delete the
   matching rows first when importing into a populated table). V170 only deleted
   rows — it did not drop the tables.
4. **Files**: the 16 UI bundles never left git; restore `languages.json` /
   `schema.json` from the tag (their checksums are in
   `exports/l5-final/catalog-manifest.json`).
5. **Note**: `platform_languages` / `platform_translations` rows were kept by L5
   (8/8), so they need no re-import.

## 5. Residual risks

- **Staging E2E unproven** until M6-03: the matrix is unit/widget/golden/server
  integration level; real deployed journeys (and real-device offline) remain open.
- **es/fr golden coverage is sparse** by design: Arabic has RTL goldens across all
  screens (55), while es/fr are pinned by widget tests plus 6 es / 3 fr locale
  shots. A per-screen golden for every locale was not part of the L2 acceptance
  and would multiply the golden surface by 4.
- **MigrationIntegrityTest** assumption-skips on hosts without Docker (this host);
  CI covers the container path.
- **Goldens are Windows-rendered and DPR-1.0**; they matched on this host and are
  reproducibility-checked in CI.
- The **restore procedure has not been executed** in this card (by instruction).
- `de` remains a dormant registry row (Q110) and the report-language catalog
  intentionally offers registry languages independent of the 4 UI locales
  (report language ≠ UI language is the design, not a bug).

## 6. Verification commands (this branch)

Full transcript lives in the L6-01 row/session log of PROGRESS.md. Results:

- `server`: `mvn -B verify` (env from `server/.env.local`, never printed) →
  **644 run / 0 failures / 0 errors / 12 skipped, BUILD SUCCESS** (JaCoCo check
  bound to verify; 12 skips = Docker/assumption-gated suites on this host).
- `client`: `flutter analyze --fatal-infos` (workspace) → **No issues found**.
- `client`: `flutter test` → platform_admin_app **459**, workshop_admin_app
  **355**, technician_app **528**, packages/l10n **47** (46 + the added
  number/currency test) — all passed, goldens included.
- repo: `npm run gate` → **PASS (no new findings vs baseline)**.
- `node tools/loc/convert_json_to_arb.mjs --check` → **CHECK PASS** (17 files,
  frozen oracle hash).
- `node tools/loc/generate_ui_bridge.mjs --check` → **CHECK PASS**
  (4,777 cases; platform 1,578 / workshop 1,676 / technician 1,863).
