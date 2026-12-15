# L0-01 — Localization inventory, baseline and git tag (2026-12-16)

Baseline tag: **`pre-loc-simplification`** (annotated) → `559b9e44748319e6a08f9def9ace00f7038d6d0a`
("L0-01: record localization simplification initiative as received (PROPOSED)" — the commit on `main`
immediately before this branch's L0 changes; `main` and the tag are pushed). Branch:
`feat/l0-01-localization-inventory`. Founder approval + M-track halt are recorded in
`docs/enterprise-plan/00-decisions.md` (2026-12-16), `PROGRESS.md` and `README.md` (Part A of the card).

**Read-only statement:** no product code, bundle, migration or test was modified by L0-01. This report,
`keys-frozen.json` and `exports/` are the only new artifacts, plus the Part A plan-doc edits.

**Method:** bundle statistics measured by script from the raw JSON files (duplicate detection on raw
object pairs, not just parsed dicts); code-reference scan over `client/apps/*/lib` (273 Dart files) and
`client/packages/*/lib` (95 Dart files, generated key classes excluded from the usage side);
database figures from read-only `SELECT`s against the local stack (`:8080`/`:3306` reachable;
credentials read from gitignored `server/.env.local` inside the script only, never printed; no PII).

---

## B1. Key inventory

### B1.1 Counts per bundle × locale (16 files under `server/src/main/resources/i18n/`)

| Bundle | en | ar | es | fr | Missing ar vs en | Missing es vs en | Missing fr vs en | Keys only in a non-en locale | Empty values | Duplicate keys (raw JSON) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| common | 170 | 170 | 170 | 170 | 0 | 0 | 0 | 0 | 0 (all locales) | none |
| platform_admin | 1,408 | 1,400 | 1,391 | 1,391 | 8 | 17 | 17 | 0 | 0 | none |
| technician | 1,693 | 1,679 | 1,693 | 1,693 | 14 | 0 | 0 | 0 | 0 | **2 keys duplicated in en and ar** (see below) |
| workshop_admin | 1,506 | 1,506 | 1,506 | 1,506 | 0 | 0 | 0 | 0 | 0 | none |
| **Total** | **4,777** | **4,755** | **4,760** | **4,760** | | | | | | |

- Union per bundle = en count in every bundle (no locale-only keys anywhere). Intersection (present in
  all 4 locales): common 170, platform_admin 1,383, technician 1,679, workshop_admin 1,506.
  **39 distinct keys are missing from at least one locale** (platform_admin 25, technician 14).
- All values are strings in all 16 files (0 non-string values); 0 empty/whitespace-only values.
- Duplicate keys: `technicianBayJobsCountMany` / `technicianBayJobsCountOne` appear twice in
  `technician/en.json` (lines 8–9 and 1523–1524) and twice in `technician/ar.json` (895–896, 1509–1510),
  with **identical values** each time — harmless under last-wins JSON parsing, but L1 conversion should
  emit them once.

Missing-key lists (debt inventory; see B1.4 for referenced vs unreferenced):

- `platform_admin` missing in **ar** (8): `checklist.categories.order`, `dashChecklistHealthCaption`,
  `field.item.sensorHelper`, `help.step.basics`, `languageWorkspace.publish.activeGeneration`,
  `languages.add.field.codeHelper`, `reference.confirmRetireBody`, `step.counter`.
- `platform_admin` missing in **es and fr** (same 17): `button.moreOptions`, `checklist.health.issueFound`,
  `dashboard.config.title`, `dashboard.flow.subtitle`, `dashboard.flow.title`, `dashboard.languages.title`,
  `dashboard.reports.title`, `dashboard.workshops.jobs`, `dashboard.workshops.title`,
  `field.category.codeHelper`, `field.optionValue.codeHelper`, `jobsAcknowledge`, `jobsClose`,
  `jobsHistory`, `jobsReceiptReason`, `jobsStatusClosed`, `page.profile.password.tooShort`.
- `technician` missing in **ar** (14): `maxTyreAge`, `queueCurrentSynced`, `seedSuccess`,
  `signInExampleStarted`, `stepBasicsHelp`, `technicianAllCaughtUp`, `technicianOfTotal`,
  `technicianQueueNothingScheduled`, `technicianRampNothingTodayBody`, `technicianRampOverdue`,
  `technicianScoreHint`, `technicianSummaryReadyBody`, `technicianTapToRotate`, `technicianWelcomeBack`.

### B1.2 Key naming patterns

| Pattern | common | platform_admin | technician | workshop_admin |
|---|---:|---:|---:|---:|
| dotted, camelCase segments | 170 | 1,241 | 4 | 0 |
| dotted, other segments | 0 | 0 | 8 (`notification.JOB_*`, SCREAMING last segment) | 0 |
| flat camelCase | 0 | 167 | 1,681 | 1,506 |

Segment depth: common 2-seg 69 / 3-seg 101; platform_admin 1-seg 167 / 2-seg 211 / 3-seg 869 / 4-seg 161;
technician 1-seg 1,681 / 2-seg 12; workshop_admin all 1-seg. L1 note: ARB keys must be valid identifiers —
the generated Dart constant names (e.g. `authForgotPasswordTitle` for `auth.forgotPasswordTitle`) are a
ready-made dotted→flat mapping; flat technician/workshop keys map by identity.

### B1.3 Placeholder / ICU tokens

| Bundle (en) | Keys with placeholders | Kinds | Dominant args |
|---|---:|---|---|
| common | 0 | — | — |
| platform_admin | 158 | simple `{arg}` only | `count` ×107, `total` ×17, `language` ×14 |
| technician | 123 | simple 114; ICU `plural` 9 | `count` ×66, `total` ×20, `done` ×12 |
| workshop_admin | 93 | simple 85; ICU `plural` 8 | `count` ×58, `total` ×15 |

No `%s`/`%d`-style tokens anywhere. Two distinct measures (an earlier narrow English-only ICU
extractor reported only the first, undercounting fr/ar drift — corrected in QA review):

- **Frozen placeholder-arg mismatches: 15 bundle-keys** (technician 8, workshop_admin 7) whose
  per-locale arg sets differ. Patterns: fr arg renamed `count`→`compte` on 7 keys per bundle
  (`technicianDetectedCount`, `technicianSyncChangesOnPhone`, `technicianSyncServerChanges`,
  `technicianSyncAttempts`, `dashFloorTotal`, `dashDecisionWaiting`, `templateItemsCount`); es
  `count`→`contra`/`cuenta` on `technicianSyncChangesOnPhone`, `dashFloorTotal`, `dashDecisionWaiting`;
  ar `technicianSummaryReviewItems` (technician only) adds an extra `{item}` arg.
- **ICU selector drift: 37 bundle-locale instances** over the 17 en ICU-plural keys (technician 9 keys →
  19 instances; workshop_admin 8 keys → 18 instances) where a non-en locale does not preserve the en
  `{count, plural, …}` selector: fr translated selector `{compte, pluriel, …}` (technician 7,
  workshop_admin 7) plus technician fr `technicianBlockersToResolve` dropped to simple `{count}`
  (technician fr total 8), es renamed arg `contra`/`cuenta` (3 + 3) or dropped selector (technician
  `technicianBlockersToResolve` es), ar dropped to simple `{count}` (technician 7, workshop_admin 8).
  Across **all** keys the frozen `icu` diff totals **38** instances: the 37 above plus one reverse
  instance outside the en-ICU scope — `technician:technicianInboxUnread` ar carries an ICU plural
  where en/es/fr are simple `{count}`. An L1-02 gate comparing `icu` lists for all keys flags 38;
  scoped to en-ICU keys it flags 37.
  The ar cases keep args=`[count]`, so an args-only comparison cannot see them.

Per-key, per-locale args **and** ICU selector lists (`icu` field, broad any-keyword capture incl.
`compte:pluriel`) are frozen in `keys-frozen.json`. **L1-02 gate implication:** parity must compare the
frozen `icu` selector lists per locale against en, not just arg sets, or the 37 drift instances pass
silently. L1 must fix or explicitly waive these in the source JSON during conversion.

### B1.4 Referenced keys (generated classes + app lib usage)

Generated classes (`client/packages/l10n/lib/src/ui_messages/keys/`, generator
`tool/generate_ui_keys.dart`): CommonKeys 170, PlatformAdminKeys 1,408, WorkshopAdminKeys 1,506,
TechnicianKeys 1,681 = **4,765 vs 4,777 en keys**. Drift is exactly the 12 technician `notification.*`
keys below (present in `technician/en.json`, absent from Dart) — the generator snapshots en.json, so
these were added to the catalog after the last generation. No generated key is absent from en.

Static usage in code (distinct keys, generated-constant references in `client/apps/*/lib`):
common 52, platform_admin 784, technician 325, workshop_admin 455. Direct string literals add ≤1 per
bundle beyond constants. 126 distinct literal strings in apps match a key name present in more than one
bundle (mostly flat technician/workshop names such as `action`, `error`, `settings`) and are counted as
ambiguous, not per-bundle, because `UiStrings` resolves keys **by name** in the merged common+client
catalog — the same reason shared `packages/auth` (`SignInKeys`, `ui_message_key.dart` by-name resolution)
cannot be attributed to a single bundle.

- **Strict L5-deletion candidates** (in en, but in neither the generated classes nor apps-lib usage):
  exactly the 12 drift keys — `notification.JOB_ASSIGNED`, `JOB_REASSIGNED`, `JOB_UNASSIGNED`,
  `JOB_REJECTED`, `JOB_REOPENED`, `JOB_CANCELLED`, `JOB_PUBLISHED`, `JOB_CLOSED`, `notification.assignment`,
  `notification.reminder`, `notification.system`, `notification.review` (all `technician` bundle).
  **Not safe to delete on this evidence alone:** they appear as server-inbox fixtures
  (`technician_app/test/inspection/inbox_shots_test.dart:31-33`, `test/notification_inbox_test.dart:105-106`),
  i.e. they are expected to arrive dynamically as server `labelKey`s (cf. `reference_ui.dart:52-55`
  resolving served `labelKey`s at runtime). L5 must grep server/DB values before touching them.
- **Watchlist, NOT candidates:** en keys not statically referenced from any `lib` (common 118,
  platform_admin 624, technician 1,368, workshop_admin 1,051). These counts overstate "unused": they
  exclude by-name resolution (shared packages), server-driven `labelKey` values, test-only usage and
  server-side consumers. Treat as "prove usage before deleting", never as a deletion list.
- **Referenced keys missing from a locale:** only **1** — `technicianScoreHint` (used in the technician
  app, missing in ar). All 784 statically referenced platform_admin keys and all 455 workshop_admin /
  52 common app-referenced keys are present in every locale. No allowlist file exists in the repo; the
  server masks missing keys today via English-fill (`UiMessageService.mergedCatalogs`, en first;
  `missingKeys` reported in the manifest), so the 39 missing keys are translation debt surfacing as
  English, not blanks. Priority: `technicianScoreHint`/ar first; the 25 platform_admin keys are
  currently unreferenced statically (verify dynamic usage before retranslating).

### B1.5 Frozen oracle

`docs/qa/loc-simplification/keys-frozen.json` — sorted union (4,777 keys) with, per key × locale:
source file, `present`, value sha256 (of the UTF-8 value), empty flag, placeholders. File sha256:
`b761ebf176e7a10c0bc58628f8f8f7695b0c73f486f41d66d4fcf38514669a81`. L1 converts JSON→ARB against this
oracle: any key missing from the ARB output, or with a different value hash, is a conversion defect
unless explicitly waived in the L1 report.

---

## B2. UI-message pipeline inventory

### Server (`server/src/main/java/com/truereport/uimessages/`)

| Component | Location | Breaks if removed |
|---|---|---|
| `UiMessageController` | `api/UiMessageController.java:25` base `/api/v1/i18n/ui-messages`, permitAll `:26` | `GET /{client}/manifest :37-43`, `GET /{client}/bundle :45-52`, legacy `GET /manifest :54-59`, legacy `GET /bundle :61-67`. Removing `{client}` endpoints breaks all 3 apps' bootstrap; legacy pair only breaks non-namespaced callers. |
| `UiMessageService` | `UiMessageService.java:32-33,50-195` | `appCoverage :50-66` (also used by `PlatformLanguageController:71-72`), `manifest :68-85`, `bundle :108-132`; DB-LIVE filtering `:93-106`, en-first merge `:134-148`. Removal breaks controller compile + coverage endpoint. |
| `PlatformUiMessageCatalog` | `PlatformUiMessageCatalog.java:50,139-156,329-369` | Registry reader + startup validation (requires `en` in `languages.json` + `common/en.json` + each client `en.json`). Writers, `ReferenceService`, `LanguageReadinessService` depend on it. |
| `LanguageRegistryWriter` | `LanguageRegistryWriter.java:19-24,41-109` | `register/unregister` rewrite `languages.json` (atomic move). Called from `LocalizationService` go-live `:69-72` / retire `:147`. Removal: DB-LIVE language never advertised; bundle rejects non-registry codes (`UiMessageService:115-118`). |
| `UiMessageTranslationWriter` | `UiMessageTranslationWriter.java:29-138` | `ContentReviewListener`: on UI_MESSAGE approval mirrors REVIEWED rows to `i18n/<ns>/<lang>.json :100`. Removal: approvals never reach catalogs; bundles keep serving English. |
| `StaticLanguageSync` | `StaticLanguageSync.java:45-106` | `ApplicationReadyEvent` sync: seeds `platform_languages` from `languages.json` `:50-59`, sets default, registers LIVE codes `:70-76`. Removal: fresh DB unseeded. |
| `languages.json` | `server/src/main/resources/i18n/languages.json:1-24` | `defaultLanguage en`; languages **en/es/fr/ar only — no `de`**. Single registry source of truth. |
| `schema.json` | `server/src/main/resources/i18n/schema.json` (1,421 keys under `"keys"`) | Legacy ARB-style schema; **no runtime reader found** (repo-wide grep hits only plan docs). Dead weight candidate for L5, independent of the L1 conversion. |

### Client (`client/packages/l10n`)

- Remote fetch: `src/ui_messages/ui_message_api.dart:47-66` (`/{client}/manifest`, `/{client}/bundle?lang=`).
- Cache: `src/ui_messages/ui_message_cache.dart:32-260` (SharedPreferences store `:32-49`, per-client keys `:75-81`).
- Bootstrap gate: `UiMessageBootstrap` widget `backend_language_selector.dart:163-259` — child renders only
  when `ready && messages.isNotEmpty`; controller `ui_message_controller.dart:174-254` (cache restore →
  manifest → sync active+default → background sync). Wired in all 3 apps (`technician_app/lib/app.dart:44-61`,
  `workshop_admin_app/lib/app.dart:41-61`, `platform_admin_app/lib/main.dart:74-85`).
- No fallback: `src/remote_english.dart:5-6,24` — "an unresolved key renders as an empty string" (`?? ''`).
- **Date-locale init (hardcoded, per app):** technician `main.dart:27-30` = `en, ar`; platform
  `main.dart:31-36` = `en, ar, es, fr`; workshop `main.dart:30-36` = `en, ar, es, fr, de` (`de` at `:35`).
- **`supportedLocales` is dynamic, not hardcoded:** built from the server manifest by
  `supportedLocalesFor` (`ui_message_controller.dart:523-531`, `[en]` fallback only when manifest empty),
  passed via `supportedLocalesProvider` in all 3 apps. Consequence: `de` can never appear (not in
  `languages.json`/DB-LIVE), and technician can receive es/fr locales whose **dates** were never
  initialised — the T-G6/P-G5 discrepancy the initiative folds into L1/L2.
- **ARB/gen-l10n today: 0 `.arb` files, 0 `l10n.yaml`, no `generate:`/`arb-dir` config in any pubspec**
  (verified by glob + grep). The "generated" classes are hand-rolled by `tool/generate_ui_keys.dart`.

---

## B3. Languages / translation-desk inventory (two desks — only the UI one goes away)

### Platform admin UI

Routes (`platform_admin_app/lib/src/platform_router.dart`): `/profile/languages` → `LanguagesPage`
`:193-196`; `/configuration/translations` → `TranslationReviewPage` `:176-186`; legacy redirects
`/settings/languages` `:204-207`, `/languages` `:245`.

| File | Lines | Role |
|---|---:|---|
| `features/languages/languages_page.dart` | 1,515 | Registry/readiness console; deep-links to review desk when UI missing `:800-806` |
| `features/languages/add_language_dialog.dart` | 319 | Create language (SETUP row) |
| `features/languages/language_failures.dart` | 41 | Error-code → copy map |
| `features/languages/manual_translation_models.dart` | 239 | Manual-translation unit models (used by issue dialog, not languages_page) |
| `features/localization/translation_review_page.dart` | 3,712 | **Shared desk**: `scope=content` (CONTENT) and `scope=ui` (UI_MESSAGE) in one URL contract `:21-32,225-234` |
| `features/localization/translation_review_providers.dart` | 153 | Queue/summary/actions providers |
| `features/localization/translation_review_models.dart` | 237 | Wire scopes CONTENT/UI_MESSAGE `:3-7` |
| `features/localization/translation_issue_dialog.dart` | 475 | Publish-gate blocker dialog; deep-links to desk `:186-199` |

Providers: `platformLanguagesProvider`, `languageCatalogProvider`, `appCoverageProvider`,
`translationCoverageProvider`, `readinessProvider`, `platformConfigActionsProvider`
(`platform_providers.dart`); review providers in `translation_review_providers.dart`.
Profile Administration rows linking in: `features/profile/profile_page.dart` — Languages row
(`profile-nav-languages`, route `:764`) and Translations row (`profile-nav-translations`, route `:796`);
plus shell account menu (`pt_shell.dart:742`) and config-health LANGUAGE link
(`config_health_page.dart:20`).

Tests/goldens (all exist because the screens are live behaviour, not decoration):
`test/languages/languages_test.dart` (872 lines, 10 tests: readiness, retire, add-sheet 409 handling,
coverage sheet, RTL/200 %) + `languages_shots_test.dart` → 12 goldens (responsive/RTL/text-scale,
loading/empty/error, sheets) — note 24 stale PNGs under `test/languages/failures/` (failure artifacts,
not goldens; do not commit more). `test/localization/translation_review_test.dart` (1,526 lines, 26 tests:
URL contract, `scope=ui` deep link, approve/edit/reject/bulk, backfill, jobs) +
`translation_review_shots_test.dart` → 20 goldens incl. real-bundle es/fr/ar at 1440.
`translation_issue_dialog_test.dart` (224) + 2 row goldens. Indirect: `route_matrix_test.dart:96,99`,
`platform_shell_test.dart:94,127`, checklist stub routes.

### Server endpoint classification

`PlatformLanguageController` (`/api/v1/platform/i18n`, PLATFORM_ADMIN) — **split verdict**:

| Endpoint | Verdict |
|---|---|
| `GET /languages/{code}/apps :70-76` (per-app UI coverage) | REMOVE-UI (L5) |
| `GET /languages :78-81`, `GET /languages/catalog :84-95`, `POST /languages :97-106`, `DELETE /languages/{code} :108-111`, `POST /languages/{code}/go-live :141-144` | REMOVE registry lifecycle (L5) — the Languages module proper |
| `GET /languages/{code}/readiness :136-139` | MIXED → REMOVE (L5): DTO mixes `uiMessages` + `content`; content half duplicated by `/coverage` |
| `GET /coverage :113-116`, `GET /coverage?language= :118-121`, `PUT /translations :123-129`, `GET /languages/{code}/backlog :131-134` | **KEEP (content)** — master-content namespaces only |

`PlatformContentTranslationController` (`/api/v1/platform/i18n/content`) — **all KEEP (content)**:
generate `:99-108`, content languages `:115-118`, backfill `:124-132`, review/summary `:134-149`,
failed jobs/retry `:151-166`, single review `:168-180`, bulk-approve `:186-197`, approve-selected
`:203-222`, units `:237-246`, coverage `:248-254`, PUT/DELETE `:256-276`. Caveat: the same endpoints
serve the desk's `UI_MESSAGE` scope — at L5 only the `scope=ui` mode (frontend slug + UI_MESSAGE entity
handling) is removed; the controller and content modes stay.

Lifecycle tables / migrations: `platform_languages` + `platform_user_language_preferences`
**V100** `:7-28`; status lifecycle + legacy `platform_translations` **V108** `:6-25`; UI-message tables
dropped **V114**; `ui_messages_path` column **V115**; generation jobs **V117**; UI review metadata was
**columns** on `platform_languages` (**V118**) and is **already gone** — dropped with the jobs tables in
**V122**. (The initiative text citing "UI review metadata V118" as live storage is stale; nothing to
export there beyond the live columns in the snapshot.) **V124** english-only cleanup; **V159** German
demotion (B5).

---

## B4. Dynamic content inventory (must NOT move — KEEP intact)

- Tables: `content_translation` + `translatable_field` **V129** (registry repair V144, 17 rows),
  `content_translation_job` **V130**, `translation_glossary` **V131** (+coverage V133), `review_note`
  **V132**; legacy `localized_content` + master tables **V4**; clean `platform_categories` /
  `platform_item_versions` **V101**; precursor overlay `platform_translations` **V108**.
- Stores/services (JDBC, no JPA entities for the translation tables):
  `ContentTranslationStore.java:18`, `TranslationJobStore.java:18`, `TranslationGlossaryStore.java:14`,
  `MasterContentService.java:54` (publish gates `:132-155,171-182,370-397`), `PlatformContentStore.java:380-399`,
  `ContentLocalizer.java:30,84-201`, `ContentSourceCatalog.java:26-43`, `DynamicContentTranslations.java:28`,
  `ContentTranslationService.java:82-165` (only REVIEWED + hash-match served, else English).
- Worker: `shared/i18n/ContentTranslationWorker.java` — `@Scheduled(fixedDelayString :15000)` `:96`,
  claim→provider→persist `:108-274`, LibreTranslate provider `:190`. Untouched by L1/L2/L5.
- Gate: `localization/TranslationGate.java:21` — blocks activation/publish while a LIVE language lacks
  REVIEWED overlays (`:107-112`, 409 `TRANSLATION_REVIEW_REQUIRED`); callers in master/template/option/
  document-type publish paths.
- Reports: `report_{en,ar,es,fr}.properties` only (no `report_de`); missing bundle → English
  (`ReportMessages.java:304-332`); picker reads LIVE registry (`ReportLanguageCatalog.java:31-65`).
- Preference: `/api/v1/i18n/me` GET/PUT (`I18nController.java:19,36-49`; `LocalizationService.java:163-189`).
  Platform app calls it (`platform_config_api.dart:96-107`); workshop/technician only set
  `Accept-Language` (`api_language_sync.dart` each). KEEP, repointed at L2/L4.

Live DB sizes are in B6/`exports/db-snapshot.md` (content_translation 20,858 rows of which UI_MESSAGE
18,810 → the content-only remainder is ~2,048 rows; glossary 1 row; translatable_field 17).

---

## B5. German gap audit (Q110 evidence) — decision confirmed

Facts, each verified in repo and/or live DB:

1. **V159** `V159__german_language_to_setup.sql:1-10` inserts nothing; it demotes a LIVE `de` row to
   `SETUP`/inactive, noting de bundles were ~99.8% English-identical.
2. **Workshops init `de` dates** (`workshop_admin_app/lib/main.dart:35`) — the sole extra app; platform
   inits en/ar/es/fr, technician en/ar only (B2). The `de` init is orphaned: dynamic `supportedLocales`
   can never admit `de`.
3. **`languages.json` lists en/es/fr/ar only — no `de`** (`:1-24`); **no `de.json`** in any bundle dir
   (16 files total) and no `report_de`/`reset_de` properties.
4. **No German strings anywhere as a catalog:** no `de` in common bundles; `reference_data` package has
   zero `de`/German hits (server-driven values); the few code hits are metadata/tests
   (`WellKnownLanguages.java:31` add-language list entry, placeholder hints `"codeHint":"de"` in
   platform_admin en/es/ar/fr, test fixtures) plus false positives (Spanish/French word "de").
5. **Live DB row (this host, 2026-12-16):** `platform_languages` has `de | Deutsch | ltr | active=0 |
   status=RETIRED` (version 335 — retired at runtime after V159's SETUP demotion). Dormant either way.
6. One nuance found by probe: `content_translation` holds `de` UI_MESSAGE rows for 4,703 distinct keys
   (mostly machine, near-English copies per V159's note). That is DB state, not a shipped catalog, and
   does not change the decision; L5 cleanup must decide their fate explicitly.

**Decision (recorded 2026-12-16 in `00-decisions.md`, Q110 answered): drop `de` from app locale init
lists until a `de` catalog exists; keep the DB setup row dormant.** L1/L2 implement the init-list half;
no catalog work is authorised by this card.

---

## B6. Data snapshot / exports

- `exports/catalog-manifest.json` — sha256 + byte size + key count for all 16 bundle files plus
  `languages.json` and `schema.json` (18 entries), at baseline `559b9e44`. The catalogs themselves stay
  in git as the export (copies would only duplicate repo state).
- `exports/db-snapshot.md` — read-only DB baseline: `platform_languages` 8 rows (ar/en/es/fr LIVE+active,
  en default; bn SETUP; de/fa/he RETIRED, all inactive), `platform_user_language_preferences` 0 rows,
  `content_translation` 20,858 (REVIEWED 15,553 / PENDING_REVIEW 5,304 / STALE 1; UI_MESSAGE 18,810,
  ITEM 489, ISSUE_FIELD 832, …; MACHINE 20,615 / AUTHORED 243), `content_translation_job` 35,479,
  `translation_glossary` 1, `translatable_field` 17, `localized_content` 65, `platform_translations` 8.
  No user PII dumped (registry rows + aggregate counts only).
- **Keys only in DB (probe, read-only):** `content_translation` UI_MESSAGE rows cover 4,739 distinct
  qualified keys (ar 4,679 / de 4,703 / es 4,724 / fr 4,704 distinct per lang). **16 qualified keys exist
  only in DB, not in any JSON catalog** — all REVIEWED: 13× `platform_admin:reference.*` transitions keys
  + `page.translationReview.shortcuts`, `technician:technicianNotesCount`, and
  `workshop_admin:forgotPasswordBody` (deleted from bundles in M0-08; DB row orphaned). L1's oracle is
  JSON-only by design; L5 must explicitly dispose of these 16 DB rows + the de UI_MESSAGE set.
- The compose `truereport-i18n` volume **cannot be inspected from this host** (no Docker CLI available
  in this environment); the exports above are the local baseline, as instructed.

---

## B7. Baseline git tag

`pre-loc-simplification` (annotated, "Baseline before localization simplification L0-L6") →
**`559b9e44748319e6a08f9def9ace00f7038d6d0a`** on `main` (after ff-merging `feat/m1-02-domain-session-v2`
73a779ea + the initiative-as-received commit). `main`, the m1-02 branch head and the tag were all pushed
to origin before this branch was cut. L5 rollback point = this tag.

## B8. Sign-off

Counts summary: 4,777 en UI keys (170/1,408/1,693/1,506); 39 keys missing from ≥1 locale (1 of them
statically referenced); 0 empty values; 2 identical-value duplicate keys (technician en/ar); 15
frozen placeholder-arg mismatch bundle-keys and 37 ICU-selector drift instances (B1.3); 0 `.arb` files / 0 gen-l10n configs; generated classes cover 4,765 keys with
12 notification keys in drift; DB holds 4,739 distinct UI_MESSAGE keys incl. 16 DB-only REVIEWED orphans
and a 4,703-key `de` set that was never shipped as a catalog.

Risks / unknowns for L1–L5:
1. **Dynamic key resolution is the main trap.** Server `labelKey`s, by-name `UiStrings` resolution in
   shared packages, and server inbox keys (`notification.*`) mean static grep undercounts real usage —
   the 1,368-key technician "watchlist" is mostly this effect, not dead code. L5 deletions require
   server+DB greps, not just Dart greps.
2. **Keys only in DB exist** (16 REVIEWED orphans, B6) plus ~18.8k UI_MESSAGE translation rows whose
   REVIEWED subset historically mirrored into JSON via `UiMessageTranslationWriter`. The JSON oracle
   (B1.5) freezes what ships today; DB-only rows need an explicit L5 disposition.
3. **`supportedLocales` is manifest-driven**, so L2's "single supported-locales constant" must replace
   the provider logic, not just the `main.dart` date lists, or es/fr dates stay uninitialised in
   technician.
4. Placeholder/ICU drift is wider than arg renames: 37 scoped selector-drift instances (38 all-key
   `icu` diffs incl. reverse `technicianInboxUnread` ar; fr `compte:pluriel`,
   es `contra`/`cuenta`, ar dropped selectors, extra `{item}`) — an args-only L1-02 parity gate would
   pass the ar/fr breakage silently. The gate must compare frozen `icu` selector lists per locale
   against en (B1.3); budget source-JSON fixes inside L1, not silent waivers.
5. `schema.json` (1,421 keys) has no runtime reader; confirm dead at L1 before deleting (grep says docs
   only).
6. Compose volume uninspected from this host (B6); if prod serves catalogs from the volume rather than
   the image, L5 must export it before deleting writers.

Q110 decision + evidence: B5 (drop `de` from init lists until a catalog exists; DB row dormant —
live status RETIRED/inactive). Q112 accepted for L1: shared `packages/l10n`, per-app ARBs.

**L1 consumes:** `docs/qa/loc-simplification/keys-frozen.json`
(sha256 `b761ebf176e7a10c0bc58628f8f8f7695b0c73f486f41d66d4fcf38514669a81`, 4,777 keys, sorted)
as the conversion oracle, plus `exports/catalog-manifest.json` for source-file checksums.
No waiver list exists yet; L1 creates one explicitly against this freeze.

— L0-01 inventory complete 2026-12-16 (docs/exports/tag only; no product code touched).
