Status: DRAFT, last updated 2026-12-10

# PART 2c — platform_admin_app (§§1–8)

## Platform admin app — `client/apps/platform_admin_app`

### 1. Startup and session logic

Boot (`lib/main.dart:16-34`): `AppEnv.load()` → `initializeDateFormatting` for **en/ar/es/fr only** (`:20-25`; note workshop also inits `de`) → `configureWebUrlStrategy()` (`:26`) → `createPlatformUiMessageStore()` (`:27`) → custom `platformUiMessageScope(store:, child:)` wrapper (`:29-33`, *different pattern* from the other apps' ProviderScope overrides — no `referenceStoreProvider` override here, so taxonomy store = in-memory default). App widget (`:40-78`): `platformAppTitleProvider` title (`:43,53`), `theme: platformTheme()` (`:55`, defined `:81-199` over `AppTheme.light` with `PtPalette` overrides; **no `darkTheme` and no `themeMode`** in the `MaterialApp.router` block `:52-62` — dark-mode appearance **NOT VERIFIABLE**), `UiDirectionality` + bootstrap with auth-failure→signOut (`:63-73`). Session/restore/refresh: shared `packages/auth` (Part 2a §1). Guard: **none by role** (Part 1 §1.6).

### 2. Feature modules end-to-end

Two API clients: `platform_api.dart` (hierarchy/workshops/users) and `platform_config_api.dart` (everything else, ~800 lines).

| Module | Logic (verified) |
|---|---|
| **Dashboard** `/dashboard` | `overviewProvider` (`platform_providers.dart:754-755`) + `dashboard(days:)` (`:760`); invalidated on language change (`:317,328`) |
| **Workshops** `/workshops{,/new,/:id,/:id/edit}` | `hierarchyStateProvider` (`platform_providers.dart:100`); record page with activity feed (audit-action→label map incl. TOTP events, `workshop_activity.dart:98-108`); **create is two-step**: form validates email + password policy (`workshop_form.dart:11` atlas policy, `:168-200`), then `registerWorkshop(name, contactEmail)` (`:239`, impl `platform_api.dart:91-96` — comment: branch/location no longer collected) followed by `createUser(email, temporaryPassword)` (`:249-251`); update sends name/location/contactEmail only (`platform_api.dart:25-30`); deactivate/reactivate with reason (`:31-32,155-164`); user disable/reactivate/reset-password (`:106-142`); `transferUser` exists in *workshop* app's api (`admin_api.dart:46`) but was **not found** in platform interface grep — **UNCLEAR** |
| **Master library** `/checklist/*` | Categories/items CRUD + reorder + retire (`platform_config_api.dart:331-501`); item versions, drafts, translations, rules, publish (`:383-496`); config sub-resources replaced wholesale: metadata, evidence-rules, issue-fields, measurement-bands (`:421-486`); templates builder with **publish/approve/reject(reason)/retire** confirm-flow (`template_builder_page.dart:302-479`, status-driven primary action `:628-649`) |
| **Reference config** `/configuration/*` | Statuses/enums/dropdowns redirect to option-sets (`platform_router.dart:160-172`); transitions screen gated by hardcoded-false provider (`:271-273`); reference admin screens exist (earlier audit) |
| **Documents** `/reports/document-types` | `documentTypesProvider` (`platform_providers.dart:226`) |
| **Governance** | Config-health page + retry/invalidate (`config_health_page.dart:75-138`), impact dialog (`ImpactKey`, `platform_providers.dart:145-146`), releases list/create/transition (`platform_config_api.dart:795-811`) — releases *screen* location **UNCLEAR** (not located this pass) |
| **Languages** `/profile/languages`, translation desk `/configuration/translations` | Languages list/catalog/coverage/readiness; create (`add_language_dialog.dart:64`), retire with confirm (422=default-language/404 semantics noted `language_failures.dart:9`; UI `languages_page.dart:710-989`); translation desk: review queue, summary, failed jobs + retry, bulk approve, approve-selected, backfill, manual units CRUD (`platform_config_api.dart:82-314`). **Go-live client method: UNCLEAR** (endpoint exists server-side; not seen in client grep) |
| **Audit** `/audit-log` | Paged provider keyed by query object (`audit_log_screen.dart:92`), filters (`:181-196`), CSV/JSON export with in-flight guard (`:51-85,143-150`), retry invalidation (`:162`) |
| **Profile/Settings** | Profile + languages + password dialog (change-password via shared auth controller) — files from earlier audit; **no TOTP enrol/recovery UI** (0 hits) |

**States:** `when()` loading/error/data + explicit retry invalidations are the norm (audit `:157-162`, governance `:138`); empty states per-screen **UNCLEAR** (not exhaustively read).

### 3. Role and permission logic — what a non-platform session reaches

- **Router: everything.** Any authenticated session passes (`platform_router.dart:262-266`) and lands on `/dashboard`. A technician/workshop-admin credential opened in this app renders *every* screen — workshops, checklist, governance, languages, audit — with all data calls then failing server-side (platform routes require `PLATFORM_ADMIN`, backend `SecurityConfig.java:98` from earlier verified reads). Consequences: (a) full UI disclosure (names, structure, error shapes) to non-platform users; (b) confusing error screens instead of a clean redirect; (c) when org/plan/suspend screens are added here, they inherit the same exposure unless the guard is fixed in M1. The shell's role switch (`platform_shell_sheets.dart:25-32`) only picks a *label*.
- **2FA end-to-end (client):** login → server `requiresTwoFactor` → `AuthChallenge` → login page swaps to code entry (`platform_login_page.dart:29,175-176`), code validated as 6-digit TOTP *or* 11-char `#####-#####` recovery format (`:112-122`) → `verifyTwoFactor(challengeToken, code)` (`:60`) → session. **Enrolment has no UI in any app** (grep-verified): server enrol/confirm/recovery endpoints exist (`AuthController.java:47-62` from earlier reads) but users can only enrol via raw API today. This is the platform-side half of gap W-G1.

### 4. Offline / caches

Web-only app; no offline store. All data providers `autoDispose` (hierarchy, overview, dashboard, config-health…); language change invalidates overview (`platform_providers.dart:317,328`). Persisted state: secure-storage session (shared), SharedPreferences UI-message cache via platform store (`main.dart:27` — mechanism difference vs shared store **UNCLEAR**), reference taxonomy **in-memory only** (no override in `main.dart`). For org/plan data (M2/M3): same provider patterns apply; plan/usage caches must be tenant-keyed (Part 4) — today nothing is tenant-keyed because there's one tenant concept (platform-global).

### 5. Job lifecycle (platform view)

**N/A as operator:** this app has no jobs feature (no jobs screens/api methods found). It observes jobs only indirectly: dashboard counts (overview/dashboard providers), hierarchy member counts, and audit events (workshop activity feed maps job/audit action codes, `workshop_activity.dart`). Org/plan screens will follow the same observe-and-manage-metadata pattern.

### 6. Reports / PDFs / public links / delivery

Platform app configures *document types* only (`documentTypesProvider`); it does not render reports, PDFs, QR, or deliveries client-side (no report/pdf methods in either platform api file — grep-scoped negative). Server-side delivery oversight endpoint exists (backend part) — client consumption **UNCLEAR/NOT FOUND**.

### 7. Localization

Boot locales en/ar/es/fr (`main.dart:20-25`) — **`de` missing** vs workshop app (which inits de). Title via l10n key with fallback (`platform_providers.dart:87-94`). The translation desk in this app *is* the pipeline that produces every other app's strings (review/approve/backfill/manual units, §2) — i.e. this app is both consumer and producer of the bundle system. RTL via `UiDirectionality` (`main.dart:64`).

### 8. Per-app config

Web-only (no android/ios folders, earlier audit); conditional web URL strategy (`main.dart:13-14,26`); light-derived theme only (§1); no flavors; `PtBreakpoints` 600/1024/1440 (`pt_tokens.dart:6-9`).

## Org-management fit (extra focus)

- **Where orgs live:** the nav is a hardcoded const 5 (`platform_nav.dart:56-87`) and Workshops is destination #2. Cleanest fit (Part 3 decision): reframe that destination as **Organisations → drill-down to branches** (hierarchy already models workshop→users; org becomes the level above). Plans/usage/suspend are record-page sections/sheets on the org record (mirroring workshop record sheets), not new top-level destinations.
- **Per-screen shell consequence:** screens wrap themselves in `PtShell` individually — **22 files** use `PtShell`; the alternate `PlatformShell` (`components/platform_shell.dart:23`) has *zero* feature consumers (only definition files matched grep). New org screens must remember to wrap, and wrapping inconsistently (some screens shell-less) is already possible today. Part 4 recommendation: hoist shell into the router (ShellRoute, like workshop app) as part of M1 — this becomes a mandatory M1 card, not polish.
- **Cache consequence:** hierarchy/overview providers are platform-global (correct for platform app); org additions stay global-scoped (platform admin sees all orgs) — no switch-leak concern *here*, unlike workshop app.

## LOGIC GAPS (platform admin)

| # | Gap | Evidence | Proposed resolution (owner) |
|---|---|---|---|
| P-G1 | **No router role guard** — any session reaches every screen | `platform_router.dart:262-266` | M1: `platformAdmin` guard + redirect test (mandatory before org screens) |
| P-G2 | **No TOTP enrol/recovery UI anywhere**; M0 flag flip locks out unenrolled admins with no in-app recovery path | grep §2; `login_no_2fa_test.dart:3` | M0 (sequence fix below): enrol UI in platform profile + workshop settings first |
| P-G3 | Per-screen `PtShell` wrapping (22 files) + dead alternate `PlatformShell` | §2/§1.2 evidence | M1: router-level ShellRoute; delete dead shell |
| P-G4 | Nav is `static const` 5 items — org entry needs nav model change, not just a new route | `platform_nav.dart:56-87` | M1/M2: nav entries carry visibility predicate (Part 4) |
| P-G5 | Boot locales omit `de` (workshop inits it) | `main.dart:20-25` vs workshop `main.dart:19-25` | M1: init from manifest languages (shared fix with T-G6) |
| P-G6 | No `darkTheme`/`themeMode` — system-dark appearance undefined | `main.dart:52-62` | M4: explicit light-only `themeMode` (match other apps) |
| P-G7 | Workshop creation is two non-atomic calls (register → create first admin); mid-failure orphans a workshop without admin | `workshop_form.dart:239-251` | M1: single server endpoint (org+branch+owner atomic) — also the org-creation shape |
| P-G8 | `transferUser` in workshop app's api but not platform interface grep | W §2 / `platform_api.dart` | M2: reconcile to one hierarchy client in platform app |
| P-G9 | Releases screen + language go-live client wiring **UNCLEAR** | §2 | Resolve in M1 discovery card before governance/org screens |
| P-G10 | Reference taxonomy in-memory only (same as workshop) | §4 | M1: persisted store (shared fix W-G8) |

## Corrections the saved M0 spec needs (from W-G1 + P-G2, T-G3, T-G9, T-G8)

1. **M0-08 scope grows:** add *TOTP enrolment + recovery-code UI* (platform profile + workshop settings) and *workshop login verify surface* (`verifyTwoFactor` call — currently zero calls in workshop lib). Without these, flipping `ADMIN_TOTP_REQUIRED` (M0-03) locks out every unenrolled admin. **Order change:** enrol/verify UI ships *before* the prod config flip; add acceptance test “unenrolled workshop admin can enrol and log in with TOTP”.
2. **M0 §G rule 7 is wrong as written** (“forced to enrol at login” — no such client flow exists; challenge at workshop login is an error state). Rule must be rewritten: enrolment is a profile action, verify is a login action, both new M0-08 work.
3. Technician enrolment remains server-forbidden (product decision) — M0 must not add technician TOTP UI; keep `unsupportedStep` behaviour.
4. Technician sync is **not manual-only**: reconnect listeners at `bay_home_page.dart:160-169` and `assessment_screen.dart:1178-1182` auto-flush. M0 test plan must cover reconnect-sync (and M1's branch-switch design must account for listeners firing mid-switch).
5. Remove the UNCLEAR: replay order is `ORDER BY created_at ASC` (`offline_store.dart:545`) — M0/M1 tests can assert deterministic replay; dependent-op ordering (evidence→assessment) is by creation time only, still a design constraint to note in M1.
6. Add to M0-08 a technician iOS Info.plist verification/fix card (add `NSCameraUsageDescription`/`NSPhotoLibraryUsageDescription` or prove plugin injection via device build).

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI; server TOTP dormant (flag off), removal
optional later. In THIS file: P-G2 = **SUPERSEDED (moot)**; §3's enrolment-gap
analysis and correction items 1–3 above are void — the platform login verify
surface (`platform_login_page.dart:54-65`) becomes dormant code, kept or
removed as optional cleanup. Kept from the corrections: reconnect-sync tests,
replay-order note, iOS plist card. Re-evaluate 2FA for PLATFORM_ADMIN only
before enterprise/SSO sales (open-questions Q49).
