Status: DRAFT, last updated 2026-12-10

# Enterprise Localization Simplification — initiative L0–L6 (PROPOSED, integrates with M0–M7)

Founder initiative (2026-12-10): simplify localization into (A) static Flutter ARB
UI localization bundled with apps, and (B) retained DB-driven dynamic business-content
localization. Remove the standalone Languages management module after migration.
This file is the deliverable set (§16 of the initiative brief) in plan form.
**Status: PROPOSED — founder approval of target architecture required before L1.**
Read-only analysis only until approved; no code/migration changes by this document.

## 1. Existing architecture assessment (verified this pass)

**Static UI path today (the overengineered part):**
- Backend JSON catalogs `server/src/main/resources/i18n/{common,platform_admin,technician,workshop_admin}/{en,ar,es,fr}.json`
  (+ `languages.json`, `schema.json`) served by `uimessages/api/UiMessageController`
  (manifest/bundle, permitAll) via `uimessages/UiMessageService` + catalog writers
  (`LanguageRegistryWriter`, `UiMessageTranslationWriter`, `StaticLanguageSync`).
- Client `packages/l10n`: remote manifest/bundle fetch (`ui_message_api.dart:47-62`),
  SharedPreferences cache (`ui_message_cache.dart:32-57`), generated key classes
  (common/platform_admin/technician/workshop_admin), **bootstrap gate** blocking first
  paint (`backend_language_selector.dart:159-243`), **no English fallback — unresolved
  key renders empty string** (`remote_english.dart:5-6`). **Zero `.arb` files in repo.**
- Platform Admin Languages module: routes `/profile/languages` (+legacy redirects),
  screens `features/languages/*` (list, add dialog, retire) and the translation desk
  `features/localization/*` (review page/providers/dialog) + `/configuration/translations`.
  Backed by `localization/api/PlatformLanguageController` + `PlatformContentTranslationController`
  + lifecycle tables (`platform_languages` V100/V108, UI-message review metadata V118).
- Locale init is per-app hardcoded: technician en/ar only, platform en/ar/es/fr,
  workshop en/ar/es/fr/de (verified `main.dart` lines this pass). **German gap:**
  V159 `german_language_to_setup` exists and workshop inits `de` dates, but there is
  **no `de.json` UI catalog** — a `de` bundle request has nothing to serve (L0 must inventory).

**Dynamic content path today (the part to KEEP):**
- Tables: `content_translation*` (V129–V133), glossary (V131/V133), reference taxonomy
  (`reference_domain/status_transition` V125), master item/version translations via
  `MasterContentService`/`LocalizedContent` (hybrid, logic-spec-backend).
- Worker: `shared/i18n/ContentTranslationWorker` (`@Scheduled` 15s `:96`, claim→provider→persist
  outside tx `:109-113`, 429 pause handling) + LibreTranslate provider (compose sidecar).
- Review/publish gates exist server-side (`TranslationGate`) and in template publish flows.

**Dependencies that break if Languages module is naively removed:** universal bundle
bootstrap in all 3 apps; `UiStrings` key access everywhere (generated keys); user
language preference sync (`/i18n/me`); date-locale init; report language catalogs
(`report_{en,ar,es,fr}.properties` — server-side, unaffected by UI migration);
dynamic content translation (must NOT be touched by static migration).

## 2. Target architecture

```
STATIC UI (new)                          DYNAMIC CONTENT (kept, simplified)
─────────────────                        ──────────────────────────────────
*.arb per app (+common) in              DB tables (content_translation, glossary,
client packages(l10n)                    master item translations) — unchanged shape
  en (template) · ar · es · fr             ▲
  └─ gen-l10n → typed AppLocalizations     │ admin edits item → tabs per language
  └─ fallback: locale → en (never blank)   │ auto-translate (worker) → review queue
  └─ single supportedLocales constant      │ publish gate validates coverage
apps bundle translations;                  └─ served inside template/job/report APIs
NO backend needed for UI text              (snapshot pinned per job — unchanged)
```

- **One authoritative supported-locale list** in `packages/l10n` (en/ar/es/fr;
  `de` decision in §4-Q110 — recommend keep `de` only if catalogs actually exist,
  else drop from init lists until translated).
- **Enterprise layering (L4, minimal):** platform-supported ⊇ tenant-enabled ⊆
  platform-supported; org defaults (language + enabled subset) on `organisations`
  (tiny config, M1-era table extension); user preference = existing `/i18n/me`
  pattern repointed to local ARB selection + server sync. No tenant-created languages.
- **Reports:** server-side `report_*.properties` stay; report language = explicit
  generation parameter (already partially per job preferredLanguage); technician
  free-text is stored raw and **never** silently translated/overwritten (§10 of brief).

## 3. KEEP / REMOVE / REPLACE / SIMPLIFY / DEFER matrix

| Component | Verdict | Notes |
|---|---|---|
| Backend JSON UI catalogs + manifest/bundle APIs (`uimessages/`) | **REMOVE after L2** | Convert JSON→ARB in L1; endpoints deleted in L5 only after all apps migrated |
| Client remote bundle bootstrap gate + cache (`packages/l10n` ui_messages) | **REPLACE** | With gen-l10n + local fallback; gate deleted (app opens offline instantly — fixes T-G5 class) |
| Generated key classes (hand-rolled) | **REPLACE** | gen-l10n typed classes; keep key *names* stable where possible to preserve translations |
| Platform Languages screens (registry lifecycle, readiness, add/retire) | **REMOVE (L5)** | After L2; readiness/latest-language concepts deleted |
| Translation review desk for *UI strings* | **REMOVE (L5)**; for *business content* **KEEP** (central queue if volume justifies — L3 decides) | Two different desks today; only content one survives |
| Content translation tables/worker/glossary/gates | **KEEP + SIMPLIFY UX** | Integrate per-item tabs in master/template editors (L3); worker unchanged |
| LibreTranslate provider | **KEEP** (dynamic only) | Never required for offline inspections (published snapshots) |
| `/i18n/me` preference sync | **KEEP (repointed)** | Server sync stays; local ARB selection is source at runtime |
| Report `report_*.properties` + language catalog | **KEEP** | Server-side, independent of UI migration |
| Date-locale init lists | **REPLACE** | Derive from the single supported-locales constant (fixes T-G6/P-G5) |
| `languages.json` / language registry tables | **REMOVE (L5)** after L0 inventory | DB language rows for *content* languages stay (dynamic) |
| Per-tenant language infrastructure | **DEFER** | Org subset/default only (L4); no tenant translation infra |

## 4. Phased roadmap (objectives, deps, acceptance, rollback)

| Phase | Objective | Depends on | Acceptance | Rollback |
|---|---|---|---|---|
| **L0 Audit + baseline** | Inventory catalogs/keys/tables/volumes; de-gap (German); freeze key inventory; git tag `pre-loc-simplification` | — (now) | Inventory signed off; de decision recorded (Q110) | n/a (read-only) |
| **L1 Static foundation** | ARB structure in `packages/l10n` (shared+per-app), gen-l10n config, convert en/ar/es/fr JSON→ARB preserving strings, completeness+placeholder CI check | L0 | All 4 locales compile; key-parity report 100% or explicit waivers; fallback test (missing key → en) | Delete ARB dir; apps unchanged (not yet migrated) |
| **L2 App migration** | Migrate platform→workshop→technician: replace UiStrings bootstrap with AppLocalizations, keep selector UX (settings), date init from constant | L1; per-app sequence platform first (its Languages screens deleted last) | Each app: all screens in 4 locales, offline start (technician), goldens green per screen | Per-app revert to remote bundles (endpoints still live until L5) |
| **L3 Dynamic content in business modules** | Per-item language tabs in master/template editors; auto-translate + review states inline; publish coverage validation; keep central queue only if volume data justifies | L0; M2-03 hybrid split alignment | Item edit shows missing/outdated badges; publish blocked at configured coverage; worker unchanged | UI-only revert; data untouched |
| **L4 Enterprise config** | Org enabled-languages subset + default (V-extension on organisations), user pref resolution order platform⊇tenant⊇user | M1 org model | Tenant isolation tests (Q110 rules); subset enforced in selector lists | Ignore columns (defaults = all enabled) |
| **L5 Legacy removal** | Delete Languages module screens/routes, ui-messages endpoints+writers, bootstrap/cache, registry tables (after export), unused tests/config | L2 all apps + L3 live | Grep zero consumers; full suites green; export archived | Restore from git tag (L0) — endpoints deletion is the point of no return, gated |
| **L6 Testing + readiness** | Full §13 matrix: 4-locale journeys, offline technician, RTL ar, report languages, migration/rollback drills | L2–L5 | GO-LIVE-GATE localization rows added + green | n/a |

Sequencing vs enterprise modules: **L0 now** (with M0). **L1 before M1-09** (M1-09's
locale-init/i18n-fallback work is subsumed — do not build fallback twice).
**L2 platform app can run parallel to M2** (its Languages removal touches platform
console work — coordinate with M2-04). **L3 inside M2-03/M4 windows** (master/template
editors). **L4 with M1-04** (org columns ride the same migration train — renumber!).
**L5 after pilot gate** (no customer-facing removal mid-pilot). **L6 with M6-11 pen-test pack.**

## 5. Migration & data preservation (summary)

L0 exports: JSON catalogs (git), DB language/content-translation dumps, deployed
volume check (`truereport-i18n` volume from compose), user-preference snapshot.
Staged conversion script JSON→ARB with placeholder-diff validation; keys renamed
only via mapping table (no silent renames). Dynamic-content tables untouched by L1/L2.
Legacy endpoint/table deletion only in L5 after consumer grep = 0 + staging soak.

## 6. Testing (summary — full matrix in brief §13)

Per phase: key-parity + placeholder compile checks (L1); per-app locale goldens
en/ar/es/fr + RTL ar (L2); offline technician journey on airplane-mode emulator
(L2/L6); dynamic publish-gate fixtures (L3); tenant subset isolation (L4);
report in explicit language ≠ UI language (L6). Lock in M6-07 dashboards:
bundle-manifest error counters die with the old system (delete widgets).

## 7. Open decisions for founder (ask in next batch round)

- Q110 German: keep `de` as 5th supported UI language (needs de translations produced)
  or drop until translated? **Default: drop from init lists until catalogs exist; keep DB setup row dormant.**
- Q111 Central content-review queue: keep standalone after L3 inline tabs? Default: keep only if pilot translation volume > agreed threshold.
- Q112 ARB generation tooling: Flutter `gen-l10n` in `packages/l10n` vs per-app `l10n.yaml` — default: one shared package, per-app ARB files, generated classes per app.

## 8. Master-plan integration (cards)

Proposed cards (PROPOSED in PROGRESS.md, awaiting founder approval of target):
L0-01 inventory+baseline (S) · L1-01 ARB foundation+conversion (L) · L1-02 completeness CI gate (S) ·
L2-01 platform migration (M) · L2-02 workshop migration (M) · L2-03 technician migration incl. offline proof (M) ·
L3-01 inline item translations (M) · L3-02 publish coverage gates (S) · L4-01 org language config (S, with M1-04) ·
L5-01 legacy removal (M) · L6-01 full-matrix regression (M).
**Supersedes:** M1-09 scope (folded into L1/L2), T-G5/T-G6/P-G5 fixes (solved structurally in L1/L2).
**Does not change:** M3 billing, M4 branding (brand strings are data, not keys),
M5 providers, M6 ops (except bundle metrics), M7 signup (uses L2 workshop app).
