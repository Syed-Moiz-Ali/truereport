Status: DRAFT, last updated 2026-12-10

# VERIFICATION PASS — Part 1/3: Steps 1–2 (Re-verify + Resolve UNCLEARs)

Fresh reads this session; earlier answers not trusted.

## Step 1 — Re-verification

### (a) Part 1 / Part 2 client claims

| Claim | Verdict | Fresh evidence |
|---|---|---|
| `Session.role` = highest-privilege membership; `workshopId` = `memberships.first` — can disagree | **CONFIRMED** | `client/packages/domain/lib/src/session.dart:18-32` (loop, comment `:22-24`), `:40-41` |
| `Role` has 3 values; unknown API role degrades to technician (no crash) | **CONFIRMED** (new detail) | `role.dart:1-4` values+`apiValue`; `:10-25` `fromApi` → `leastPrivilege` |
| Membership = `{workshopId, workshopName, role}` | **CONFIRMED** | `membership.dart:3-18` |
| Workshop guard: exact `workshopAdmin` only, else `/unauthorized` | **CONFIRMED** | `admin_router.dart:63`, `:89` |
| Platform guard: any session passes; only transitions flag | **CONFIRMED** | `platform_router.dart:262-275` |
| Technician guard: `role != technician` → unauthorized | **CONFIRMED** | `technician_router.dart:37-52` (pure fn) |
| Workshop shell selection is enum-index based (`selectedIndex: activeSection?.index`, `values[index]`) | **CONFIRMED** | `workshop_admin_home.dart:134-135`; fixed destinations `:90-121` |
| Platform nav = static const 5 items | **CONFIRMED** | `platform_nav.dart:56-87` |
| Offline Drift: no workshop column | **CONFIRMED + STRENGTHENED** | `offline_database.dart:21` schema v1; tables `:26-102` key fields are `job_id`/`key`/`evidence_id` only — **no workshop_id and no user_id anywhere**; indexes job-scoped `:103-114` |
| Branding literals at `signin_mark.dart:14`, `pit_brand.dart:37`, `shell_identity_strip.dart:63` | **CONFIRMED but INCOMPLETE in Part 1** | Fresh grep adds: `signin_copy.dart:20`, design_system `technician_shell.dart:43`, platform `platform_identity_strip.dart:136,583`, `pt_shell.dart:300,979`, `platform_shell_sheets.dart:448`, workshop `ws_shell.dart:274,563`. Part 1 undercounted hardcoded sites |
| `RoleHomeScaffold/RoleHomeShell` zero usages | **CONFIRMED** | grep `RoleHome` → only definition file `role_home.dart:10,91-98` |
| No workshop switcher / no org concept in clients | **CONFIRMED** | Part 1 grep (false positives only); `Session`/`Membership` have no org fields (above) |

### (b) Backend claims the client plan depends on

| Claim | Verdict | Fresh evidence |
|---|---|---|
| JWT access claims = `uid, role, sid, purpose=access`, optional `wid`; challenge = `uid+purpose=2fa` | **CONFIRMED** | `shared/security/JwtService.java:29-44`, `:47-56` |
| Token role+wid come from **primary** membership (fallback: first ACTIVE) | **CONFIRMED** | `identity/AuthService.java:365-375` (`findFirstByUserIdAndStatusAndPrimaryTrue` `:370`, fallback `:371`) |
| Login + refresh + `/me` return *all* ACTIVE memberships | **CONFIRMED** | `AuthResponse.java:5-13` (user, memberships, requiresTwoFactor, challengeToken); `AuthService.java:174-175` refresh, `:352-353` completeLogin, `:242-243` `memberships()` = ACTIVE only; `MeResponse.java:5` |
| `MembershipDto` = `{workshopId, workshopName, role}` only | **CONFIRMED** | `identity/api/MembershipDto.java:5` |
| Refresh flow: hash lookup → reuse of revoked = family revoke + 401 → rotate in same family → new access re-resolves role | **CONFIRMED** | `AuthService.java:154-175` (`revokeFamilyAndAudit:159`, rotation `:170-173`) |
| Per-request checks: user ACTIVE, platform-admin⇒wid null, non-platform⇒wid required + membership ACTIVE + workshop ACTIVE | **CONFIRMED** | `shared/security/CurrentUserService.java:48,57,59,61-68` |
| Any endpoint already returns org/branding data | **CONFIRMED ABSENT** (scoped grep) | grep `organisation\|organization\|branding\|logoUrl\|primaryColor\|subdomain` over `identity/ tenancy/ localization/api/ jobs/api/` → empty. Exhaustive all-module search **NOT VERIFIABLE** this pass — scoped claim only |

### (c) M0 / Task-3 claims re-spot-checked

| Claim | Verdict | Evidence |
|---|---|---|
| Prometheus public | **CONFIRMED** | `SecurityConfig.java:91` |
| Technician cleartext | **CONFIRMED** | `AndroidManifest.xml:8` |
| CI: flutter test technician only; Maven `-DskipTests` | **CONFIRMED** | `ci.yml:34-35`, `:49`; `server/Dockerfile:7` |
| ReportService hybrid dispatch (legacy-first `adminForJob`, clean fallback) | **CONFIRMED** | `ReportService.java:129,135,149` + clean-check sites `:219,267,302` |
| No `ProductionSafetyGuard` test exists | **CONFIRMED (new)** | grep in `server/src/test` → empty; shared tests are only `RetentionServiceTest`, `PiiSearchTest`, `InstantTimesTest`, `PageValidatorTest` |

**Inferred-not-read flags from earlier outputs:** Part 1's platform-shell wrapping and workshop sub-route builders were marked UNCLEAR then — now resolved in Step 2. Part 2 effort/risk ratings were judgement, not claims. The original full-repo audit's per-endpoint lists were sub-agent-derived; only spot-checked here, not exhaustively re-verified — treat non-spot-checked endpoint minutiae as **NOT VERIFIABLE** until M1 implementation reads them.

## Step 2 — Resolve every UNCLEAR

| Item | Resolution | Evidence |
|---|---|---|
| `PitTokens.bpMedium` | **RESOLVED: 600** (bpLarge=1200) | `pit_tokens.dart:91-93` |
| `TrBreakpoints` (design_system) | **RESOLVED: phone=600, tablet=900, desktop=1200** (no `wide`); `AppBreakpoints` aliases phone/tablet only | `generated/tokens.g.dart:336-339`; `tokens.dart:716-717` |
| Membership fields | **RESOLVED**: `{workshopId, workshopName, role}`; unknown role string → technician | `membership.dart:3-18` |
| Theme entry points (all 3 apps) | **RESOLVED**: technician `app.dart:35` `buildPitTheme(AppTheme.build())`; workshop `app.dart:32` `wsTheme()`; platform `main.dart:55,81-82` `platformTheme()` over `AppTheme.light`. All `MaterialApp.router` (`:31/:28/:52`) | as cited |
| Technician sign-out clears Drift? | **RESOLVED: NO.** Sign-out clears secure-storage session only (`auth_controller.dart:145-158`, `session_store.dart:36` deletes the one key). Technician callers (`app.dart:57`, `profile_page.dart:167`) call only `authController.signOut()`; no Drift clear found. **Offline data survives sign-out on device → register** | as cited |
| `adminShowcaseProvider` consumers | **RESOLVED: none.** Only the definition exists (`admin_providers.dart:38`); grep over lib+test = 1 hit. Dead provider | as cited |
| Workshop job sub-route builders | **RESOLVED**: `new`→`JobSetupPage` (`admin_router.dart:151-153`), `:id`→`JobRecordPage` (`:155-158`), `edit`→`JobSetupPage(jobId)` (`:160-163`), `review`→`JobReviewPage` (`:165-168`), `publish`→`JobPublishPage` (`:170-173`), `report`→`JobReportPage` (`:175-180`) | as cited |
| Platform shell wrapping point | **RESOLVED: per-screen opt-in.** `PlatformShell` class `platform_shell.dart:23` is used by individual feature screens (dashboard, checklist frame, audit log, documents, governance, languages, master library…); it is **not** applied in `main.dart`/router. Screens that forget it render shell-less — Part 3 must account | as cited |
| `TemplateScope` definition | **RESOLVED**: `packages/domain/lib/src/template_contracts.dart:2-14` — `{platform('PLATFORM'), workshop('WORKSHOP')}`; `fromJson` maps *anything* non-WORKSHOP → **platform** (unknown ORG scope would silently become platform on old clients — register item) | as cited |
| `video_compress` vendored vs hosted | **GENUINELY UNKNOWABLE FROM REPO (static read)**: workspace member (`client/pubspec.yaml:19`, package exists) + hosted dep (`technician_app/pubspec.yaml:40`) + **no `video_compress` entry in `client/pubspec.lock`** (grep-verified). Who: implementing dev runs pub resolution print (read-only forbids `pub get` here) | as cited |
| Flyway Java-migration discovery | **Code facts RESOLVED, runtime behaviour GENUINELY UNKNOWABLE statically**: locations are SQL-only (`application.yml:42`); 12 Java migrations sit in `java/db/migration/` (V16…V146 listed); `MigrationIntegrityTest` configures only `classpath:db/migration` (`:54`, verified earlier). Whether the deployed jar applies Java migrations must be proven by running M0-09's migration test — who: M0-09 implementer | as cited |
| `APP_ENCRYPTION_KEY` vs `APP_PII_KEYS` mechanics | **RESOLVED mechanics**: `SecretCipher` key = `truereport.encryption.key` (`EncryptionProperties.java:5-6`, `application.yml:95`) — encrypts TOTP secrets. `PiiCrypto.fromStrings` (`PiiCrypto.java:54-76`): non-empty `APP_PII_KEYS` ring wins; else fallback key registered under active id (default `v1`). **Which is set in any deployment: UNKNOWABLE from repo** (env not in repo; moot under no-prod-data except seed) | as cited |
| Guard test file names | **RESOLVED: none exists** for `ProductionSafetyGuard` (see Step 1c) | as cited |
| X-Forwarded-For in rate-limit filter | **RESOLVED: trusts first `X-Forwarded-For` header value** (`PublicReportRateLimitFilter.java:58`), fallback `getRemoteAddr()` (`:62`). Spoofable when API port is directly reachable (current Compose publishes the port); whether a proxy strips XFF in any real deployment = **deployment UNCLEAR** | as cited |
| Breakpoint-system precedence per screen | **PARTIALLY RESOLVED**: values all known (600/1024/1440 app-local; 600/900/1200 design_system; technician 600/1200). Which wins per existing screen = **NOT VERIFIABLE** without reading every screen — Part 4 standardisation decision stands on shell evidence only | as cited |
