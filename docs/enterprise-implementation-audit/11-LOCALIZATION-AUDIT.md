# 11 - Localization Initiative (L0-L6) Audit

Audited at HEAD `5f914e2`. Plan source: `localization-simplification.md`
(APPROVED v2, L-D1..L-D5), `00-decisions.md` 2026-12-16.
Evidence: ARB tree, generated l10n, backend suite (`inventory/surefire-summary.tsv`),
Flutter suites (all apps + l10n package 47/47).

## Requirement checks

| Card | Approved requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| L0-01 | Inventory + baseline + tag | `docs/qa/loc-simplification/L0-INVENTORY.md` exists; annotated tag `pre-loc-simplification` referenced in plan; inventories catalogs, DB tables, volumes, prefs | VERIFIED_COMPLETE |
| L1-01 | ARB foundation, JSON->ARB, English fallback, typed keys | 16 ARB files (4 catalogs x en/ar/es/fr) under `client/packages/l10n/arb/`; generated typed localizations; `arb_fallback_test.dart` + `ui_bridge_test.dart` in the green l10n suite (47/47) | VERIFIED_COMPLETE |
| L1-02 | Completeness/placeholder/plural CI gates with shrink-only waivers | `l10n_gates_test.dart` (including PROBE cases) in the green l10n suite; CI runs the l10n suite (`.github/workflows/ci.yml:87`) | VERIFIED_COMPLETE |
| L2-01 | Platform app UI from bundled ARB | `bundled_locale_test.dart` in the green platform suite; boot proof with a throwing fetcher | VERIFIED_COMPLETE |
| L2-02 | Workshop app UI from bundled ARB | `bundled_locale_test.dart` in the green workshop suite | VERIFIED_COMPLETE |
| L2-03 | Technician app UI from bundled ARB + offline start | `bundled_locale_test.dart` incl. airplane-mode shell in the green technician suite | VERIFIED_COMPLETE |
| L3-01 | Inline item/category/template translation tabs with review states | `inline_translation_tabs_test.dart` in the green platform suite; backend `DynamicContentTranslationsTest` 10/10, `ContentChangePublisherTest` 8/8 | VERIFIED_COMPLETE |
| L3-02 | Publish coverage gates with configurable threshold | `TranslationGateCoverageTest` 9/9 green; gate invoked in category activation (`MasterContentService.java:296-306` pattern) and template publish | VERIFIED_COMPLETE |
| L4-01 | Org language subset/default config | `OrganisationLanguageIntegrationTest` 2/2, `OrganisationLanguageServiceTest` 9/9 green; `V168` columns | VERIFIED_COMPLETE |
| L5-01 | Legacy localization removal (post-migration) | Server `uimessages` module gone (only `localization` remains); `V170__remove_ui_message_translation_rows.sql`; `L5-01-REPORT.md` records grep-zero + suites green; rollback tag + `exports/l5-final` recorded | VERIFIED_COMPLETE |
| L6-01 | Full-matrix regression + readiness | `L6-READINESS.md` matrix (14 covered / 1 blocked / 0 failed); 72 RTL goldens; Playwright-on-staging row blocked (no staging host) | PARTIALLY_IMPLEMENTED (one externally blocked row) |

## Founder decision checks

- Exactly 4 UI locales from one shared constant: `supportedLocales` = ar/en/es/fr
  (`common_localizations.dart:98-102`); no `de` catalog or init.
- English fallback, never blank: `arb_fallback_test.dart:26`, `ui_bridge_test.dart:103`.
- Static/dynamic split: static UI is ARB; `content_translation*` pipeline and worker remain.
- Tenant config is subset + default only (`OrganisationLanguageService`), never tenant-created languages.

## Gaps

- **L6 Playwright journeys on staging** are blocked by the absent staging host
  (external). Everything runnable locally passes.
