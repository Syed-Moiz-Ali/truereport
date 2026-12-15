Status: APPROVED v2 (founder, 2026-12-16), last updated 2026-12-16

# Enterprise Localization Architecture — Simplification and Refactoring (Initiative L0–L6, APPROVED v2)

Full-coverage rewrite against the founder brief (17 sections). Verified evidence
from code reads this pass + earlier audits. **APPROVED v2 (founder, 2026-12-16)
— see §17 decision log (L-D1..L-D5) and `00-decisions.md` 2026-12-16 (v2).**
L0-01 DONE 2026-12-16 (`docs/qa/loc-simplification/L0-INVENTORY.md`); L1 proceeds.

## §1 Objective
Simplify localization into (A) bundled static Flutter ARB UI text (en/ar/es/fr,
English fallback, offline always) and (B) retained DB-driven dynamic business-content
localization. Remove standalone Languages management after migration. No new
infrastructure; tenant config minimal (§9).

## §2 Existing architecture (verified)
- **Static path:** backend JSON catalogs `server/.../i18n/{common,platform_admin,
  technician,workshop_admin}/{en,ar,es,fr}.json` → `uimessages/api/UiMessageController`
  (manifest/bundle) → client `packages/l10n` remote fetch + SharedPreferences cache
  (`ui_message_cache.dart:32-57`), hand-rolled generated key classes, bootstrap gate
  (`backend_language_selector.dart:159-243`), **no English fallback (blank strings)**.
  **Zero `.arb` files** in repo (verified).
- **Languages module:** platform routes `/profile/languages`, translation desk
  `/configuration/translations`; screens `features/languages/*`,
  `features/localization/*`; backend `PlatformLanguageController`,
  `PlatformContentTranslationController`, lifecycle tables V100/V108/V118.
- **Dynamic path (keep):** `content_translation*` V129–V133, glossary V131/V133,
  reference taxonomy V125, `MasterContentService` item translations,
  `ContentTranslationWorker:96` (15s, provider outside tx `:109-113`, 429 pause),
  LibreTranslate sidecar (compose internal).
- **Reports:** `report_{en,ar,es,fr}.properties` + `templates/report/*` (server-side, kept).
- **German anomaly:** V159 `german_language_to_setup` + workshop `de` date-init,
  but **no `de.json` catalog** — Q110 decision needed.
- **Breakage if removed naively:** all `UiStrings.of(context)(Keys.*)` call sites,
  bootstrap gate, `/i18n/me` preference sync, date-locale init, dynamic content APIs
  (must NOT be touched), report language catalog (separate, safe).

## §3 Target architecture
Diagram in v1 retained (§3 of previous version): ARB bundled per app (shared common +
per-app files in `packages/l10n`), gen-l10n typed APIs, locale→en fallback;
dynamic content stays DB-driven with stable codes. Single `supportedLocales`
constant in shared l10n package = only definition of UI languages
(en/ar/es/fr; `de` only if Q110 keeps it *with* catalogs produced).

## §4 Removal scope (after migration only)
Remove in L5, each verified consumer-free first: Languages screens/routes,
registry lifecycle (add/retire/readiness), UI-manifest/bundle endpoints + writers
(`LanguageRegistryWriter`, `UiMessageTranslationWriter`), remote cache + bootstrap
gate client code, UI-translation review desk, locale lifecycle states.
**Never removed:** dynamic-content endpoints/tables, `/i18n/me` preference sync
(repointed), report properties, reference taxonomy reads.

## §5 Dynamic content in business modules
Item/template/category editors gain per-language tabs (source en → ar/es/fr edits,
auto-translate button per field, missing/outdated badges, review state inline).
Central review queue retained **only if** pilot volume justifies (Q111) — default
keep queue for safety-critical fields, inline for the rest. Reuse worker/glossary/gates.

## §6 Auto-translation & QC (§6 brief)
Flow: create source → generate (worker, provider outside tx — already) → manual
correct → review (safety-critical = mandatory review) → publish gate checks coverage →
served to apps. Source edit marks translations OUTDATED (existing revision mechanics
in dynamic path — verify per entity in L0). Provider failure: jobs stay queued,
admin content never lost (worker already persists claim separately `:109-113`).
Offline inspections never call provider (snapshot-pinned).

## §7 User preferences
One shared selector component (settings/profile, all apps): writes local ARB locale
+ syncs via existing `/i18n/me` endpoint; persists offline (SharedPreferences);
RTL automatic via manifest/ARB locale direction; dynamic content follows same
preference via existing `Accept-Language` sync (`api_language_sync.dart`).

## §8 Technician offline (§8 brief)
Static strings bundled (new guarantee — today first-ever launch offline can blank).
Snapshot already carries localized business content (Part 2a §4); language switch
changes *labels only*, never codes/ids/answers. Historical snapshots keep pinned
labels from download time. No new network deps in offline path (removes one: bundle fetch).

## §9 Enterprise/white-label (§9 brief)
Layers: platform-supported ⊇ tenant-enabled ⊆ platform → org default → user pref.
Tenant config = subset + default only (L4-01 columns proposed on organisations:
`enabled_languages`, `default_language` — V186+ renumber at impl). No tenant-created
languages. Tenant terminology = dynamic content (tenant-owned items/options, O5/C6),
not UI strings. Isolation: language config is org-scoped data (M1 rules); UI bundles
contain no tenant data. Future regional languages = release operation (add ARB + constant).

## §10 Reports (§10 brief)
Report labels from `report_*.properties` (kept); report language is an explicit
generation parameter (job preferred_language exists) independent of UI locale;
original technician free-text stored/served raw, never auto-translated;
Arabic PDF: existing RTL templates + fonts (report_ar exists) — verify in L6 with
golden PDFs per language; historical PDFs immutable (snapshot-pinned).

## §11 Migration & preservation (§11 brief)
L0: export catalogs (git), DB dumps (language/content tables), check deployed
`truereport-i18n` volume, snapshot user prefs, git tag `pre-loc-simplification`.
L1: scripted JSON→ARB conversion with key-parity + placeholder-diff report;
keys keep names where possible (mapping table for renames). Staged per app (L2):
remote bundles stay live until that app migrates; deletion only L5 after grep-zero
consumers + staging soak. No destructive DB ops pre-approval (standing rule).

## §12 Phases L0–L6 (objectives/acceptance/rollback)
As v1 §4 table, expanded: L0 inventory+tag (acceptance: signed inventory incl. de verdict) ·
L1 ARB foundation (acceptance: parity report 100%/waivers, fallback test) ·
L2 per-app migration platform→workshop→technician (acceptance: 4-locale goldens, offline start) ·
L3 dynamic inline editing (acceptance: publish gate matrix) · L4 enterprise config ·
L5 removal (acceptance: grep-zero + suites green; rollback = restore tag) ·
L6 full regression (acceptance: §13 matrix green). Rollback per phase in v1 table stands.

## §13 Testing (§13 brief)
Per-app: login/all screens × 4 locales (widget/golden), startup airplane-mode (technician),
language persistence + sync, template create→translate→review→publish, workshop job create,
technician online+offline execution+sync, report generation in explicit language ≠ UI language,
Arabic RTL layout goldens, date/number/currency formatting, missing-key fallback (en),
provider-failure queue behaviour, preference migration (old stored pref → new), tenant subset
isolation, responsive breakpoints. Playwright journeys on staging (M6/GAP-06 harness).

## §14 Principles
As brief: simplicity, single locale source, static/dynamic separation, offline-first,
backward compat, no parallel permanent systems, clean deletion over legacy layers.
Evidence-first deviations documented in §2/§7 (e.g. de anomaly, blank-string risk).

## §15 Master-plan integration
- **M1-09 superseded** by L1/L2 (do not build locale-init/fallback twice).
- **M2-03** hybrid split touches translation write paths — sequence L3 after/with it.
- **M1-04** carries L4-01 org language columns in same migration train.
- **M4** branding unaffected (brand strings are data). **M3** billing unaffected.
- **M6-07** dashboards drop bundle-manifest widgets at L5. **M7-01** signup uses migrated workshop app.
- Foundational now: L0, L1. Deferred: L5 removal (post-pilot soak).

## §16 Deliverables checklist
1 Assessment §2 ✓ · 2 Target+diagram §3 ✓ · 3 KEEP/REMOVE matrix §4+v1 ✓ · 4 Frontend/backend impact §2/§12 ✓ ·
5 DB/migration §11 ✓ · 6 Preservation §11 ✓ · 7 Enterprise/white-label §9 ✓ · 8 Roadmap §12 ✓ ·
9 Testing §13 ✓ · 10 Risks/rollback §12 ✓ · 11 Complexity/deps §12/§15 ✓ · 12 Master-plan integration §15 ✓ ·
13 Expected final behaviour §3/§8/§10 ✓ · 14 Decision log §17 below ✓

## §17 Decision log (founder approvals — APPROVED 2026-12-16)
| # | Decision | Default | Status |
|---|---|---|---|
| L-D1 | Adopt ARB static + DB dynamic split | **Recommended: yes** | **Approved 2026-12-16** |
| L-D2 | German: drop until catalogs exist (Q110) | Recommended: drop | **Approved 2026-12-16** |
| L-D3 | Central review queue after inline tabs (Q111) | Keep for safety-critical only | **Approved 2026-12-16** (default adopted) |
| L-D4 | gen-l10n in shared `packages/l10n`, per-app ARBs (Q112) | Recommended: yes | **Approved 2026-12-16** |
| L-D5 | Sequencing: L0/L1 now, L2 per-app, L5 post-pilot | Recommended | **Approved 2026-12-16** |

Cards (in PROGRESS.md): L0-01 DONE (2026-12-16), L1-01 DONE (2026-12-16), L1-02 DONE (2026-12-16), L2-01, L2-02, L2-03, L3-01, L3-02, L4-01, L5-01, L6-01 TODO.

## §18 Brief-coverage map (checked 2026-12-11 against founder brief §§1–17)

| Brief § | Doc § | Verdict |
|---|---|---|
| 1 Objective | §1 | FULL |
| 2 Existing architecture | §2 | PARTIAL → completed by inventory below |
| 3 Target (A static / B dynamic) | §3 | FULL, specifics added below (plurals/formatting) |
| 4 Remove Languages module | §4 | FULL |
| 5 Integrate into business modules | §5 | PARTIAL → UX constraints added below |
| 6 Auto-translation QC | §6 | PARTIAL → 7-step mapping below |
| 7 Preferences | §7 | FULL |
| 8 Offline technician | §8 | FULL |
| 9 Enterprise/white-label | §9 | FULL |
| 10 Reports | §10 | PARTIAL → enumeration below |
| 11 Migration/preservation | §11 | FULL |
| 12 Phases L0–L6 | §12 | PARTIAL → per-phase risks/estimates below |
| 13 Testing | §13 | PARTIAL → harness notes below |
| 14 Principles | §14 | FULL |
| 15 Master-plan integration | §15 | FULL |
| 16 Deliverables 1–14 | §16 checklist | PARTIAL → items 4/5/11/13 specified below |
| 17 Execution (read-only first) | header + §17 | FULL |

### §2 completion — full component inventory
- **Client:** `packages/l10n` (manifest client, bundle cache, controller, gate,
  directionality, bidi_format, 4 generated key files, remote_english plural parser);
  per-app `api_language_sync`, language selectors in settings/profile, date-init lists.
- **Backend:** `uimessages/*` (UiMessageService, catalog writers, StaticLanguageSync),
  `localization/*` (LanguageRepository, LocalizationService, TranslationRepository/Gate/
  FieldRegistry/Backlog/Readiness, DynamicContentTranslations), controllers
  (UiMessage, I18n, PlatformLanguage, PlatformContentTranslation, Glossary).
- **DB:** `platform_languages` + `platform_user_language_preferences` (V100:7,23),
  `platform_translations` (V108:10), `content_translation`+`translatable_field` (V129:4,33),
  content_translation_job (V130), glossary (V131/V133), UI-message jobs (V117).
- **Runtime:** manifest→bundle fetch, cache in SharedPreferences, bootstrap
  gate blocks paint, `/i18n/me` pref sync, `Accept-Language` propagation to APIs.
- **Breakage if removed naively:** every `UiStrings.of(context)(Keys.*)` call site,
  date formatting, preference sync, dynamic-content language resolution.

### §3 completion — plurals & formatting
Current client parses ICU-style `{count, plural, =1{…} other{…}}` by hand
(`remote_english.dart:27,50-78`). ARB/gen-l10n supports ICU plurals natively —
L1 conversion must round-trip plural clauses (parity check includes plural keys,
e.g. `pluralCategoriesOne` in generated keys). Dates/numbers/currencies:
`intl` DateFormat/NumberFormat already used per app (grep-verified mains +
formatters); L1 keeps `intl`, driven by the single locale constant; currency =
AED default in billing contexts (M3), locale-aware grouping thereafter.

### §5/§6 completion — UX + QC specifics
Inline tabs must not clutter primary flow: translations live in a dedicated
step/section of item & category editors (existing wizard step 5 pattern), with
coverage badges in listings. Auto-translation 7 steps map to today: create(en) →
generate (worker) → edit → review (safety-critical mandatory) → publish gate
(coverage %) → serve → source-edit marks outdated (L0 verifies per-entity outdated
mechanics in DynamicContentTranslations; if absent, L3-01 adds it — Q125).

### §10 completion — report surface enumeration
Headings/labels (`report_*.properties` — kept), findings/checklist results
(snapshot codes+labels), safety observations (raw technician text, never translated),
PDF + public pages (existing templates), explicit report-language parameter
(job preferred_language exists), historical PDFs immutable.

### §12 completion — per-phase risks/rollback/estimates
L0 (S): risk = missed volume-mounted catalogs → mitigate: inventory includes compose volumes.
L1 (L): risk = plural/placeholder loss → parity report gate; rollback = delete ARB dir.
L2 (M×3): risk = blank screens → en fallback tested per screen; rollback per-app revert (bundles still live).
L3 (M): risk = publish-gate false blocks → coverage thresholds tunable; rollback UI-only.
L4 (S): risk = tenant subset locks users out → default = all enabled. L5 (M): point-of-no-return = endpoint deletion; rollback = git tag restore. L6 (M): regression only.

### §13 completion — harness
Playwright journeys run on staging (M6-03) against migrated apps; DB migration
tests on representative dumps (L0 export); upgrade/rollback drill = L2 per-app revert rehearsal.

### §16 completion — impact statements
**Frontend:** l10n package replaced internals (API surface `UiStrings.of` → gen-l10n
delegates is the only app-visible change); all screens re-touched mechanically.
**Backend:** uimessages module deleted (L5); localization module shrinks to dynamic-only;
no API breaks during L1–L3 (additive), removals only L5.
**Complexity:** L0 S · L1 L · L2 M×3 · L3 M · L4 S · L5 M · L6 M (§12).
**Expected final behaviour:** platform — ARB UI, Languages screens gone, translation
tabs inside master-data editors; workshop — ARB UI, settings selector, org subset if set;
technician — ARB bundled (works airplane-mode from first launch), dynamic labels from snapshot.
