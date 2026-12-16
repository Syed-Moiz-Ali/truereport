Status: DRAFT, last updated 2026-12-10

# PART 2b — workshop_admin_app (§§1–8)

## Resolved first (carried-over items, read this session)

- **T-G3 RESOLVED — auto-sync DOES exist:** `bay_home_page.dart:160-169` listens to `connectivityProvider`; on offline→online it calls `syncAll()` then invalidates sync/job providers. `assessment_screen.dart:1178-1182` listens and flushes queued evidence on reconnect. (Part 2a §4 corrected accordingly.)
- **T-G9 RESOLVED — replay order is defined:** `pendingOperations` SQL ends `ORDER BY created_at ASC` (`offline_store.dart:545`).
- **T-G8 RESOLVED (repo-level):** technician `ios/Runner/Info.plist` contains **no** `NSCameraUsageDescription`/`NSPhotoLibraryUsageDescription`/`NSMicrophone` keys (grep-verified empty; only `INTERNET` permission found in AndroidManifest `:3`); no plugin plist exists in-repo. Whether builds inject them is **NOT VERIFIABLE** statically — device/store build test required (risk carried as T-G8).
- **Technician 2FA RESOLVED:** technician sign-in *removes* 2FA — an `AuthChallenge` result sets error `unsupportedStep` (`technician_sign_in_page.dart:15,60-61,134`). Workshop sign-in likewise maps challenge → `twoFactorRequired` error (`workshop_login_page.dart:59-60,114`); `verifyTwoFactor` is called **only** by platform app (`platform_login_page.dart:54-65`). Grep-verified zero calls in technician+workshop libs.

## Workshop admin app — `client/apps/workshop_admin_app`

### 1. Startup and session logic

Boot (`lib/main.dart:13-44`): `AppEnv.load()` (`:16`) → `initializeDateFormatting` for **en, ar, es, fr, de** (`:19-25` — broader than technician's en/ar) → `configureWebUrlStrategy()` via conditional import (`:10-11,26`) → `createUiMessageStore()` → overrides: UI store, fetcher, `referenceApiProvider` bound to api client (`:37-40`) — **no `referenceStoreProvider` override**, so taxonomy store is the default in-memory one (`reference_data/lib/src/providers.dart:19-20`). Session/restore/refresh/sign-out are the shared `packages/auth` logic documented in Part 2a §1 (same files/lines). App widget (`lib/app.dart`): `theme: wsTheme()`, `ThemeMode.light` only (`:32-33`), `UiDirectionality` (`:41`), bootstrap `onAuthFailure` → signOut (`:54`), `MaterialApp.router` (`:28,62`).

### 2. Feature modules end-to-end

API surface is one fat interface `AdminApi` (`lib/src/admin_api.dart`): platform hierarchy (`:8-52`), master content (`:54-134`), staff (`:136`), workshop templates (`:145-213`), reports/deliveries (`:172-203`), clean jobs (`:215-311`). Providers are `FutureProvider.autoDispose` (families keyed by job id / query string only — §4 leak analysis).

| Module | Flow (verified) |
|---|---|
| **Overview** `/workshop/overview` | `workshopDashboardProvider` (`workshop_job_providers.dart:59`) → `workshopDashboard({days=14})` (`admin_api.dart:311`); quick-open callbacks to jobs/staff/templates (shell switch, `workshop_admin_home.dart:224-234`) |
| **Jobs list** `/workshop/jobs` | `cleanJobsProvider.family<JobPage,String>` (`workshop_job_providers.dart:26`); router preserves `status/q/page` across detail navigation (`admin_router.dart:74-86,144-148`); counts via `cleanJobCountsProvider` (`:53`) |
| **Create/edit job** `new`, `:id/edit` | `JobSetupPage` (`admin_router.dart:151-163`) → `createCleanJob(NewCleanJob)` (`admin_api.dart:230`) / `updateCleanJob` (`:240`); template choice from `availableTemplates` (`:215`) |
| **Assign / unassign / reschedule / consent / cancel** | `assignCleanJob` (`:242`), `unassignCleanJob(jobId,reason,version)`, `rescheduleCleanJob` (`:231`), `updateJobConsent` (`:251`), `cancelCleanJob(jobId,reason,{version})` (`:249`) — all version-guarded where shown |
| **Record** `:id` | `JobRecordPage` (`admin_router.dart:157-158`); assignments (`jobAssignmentsProvider`), history paged (`jobHistory`, `admin_api.dart:287`) |
| **Review** `:id/review` | `jobReviewProvider` (`workshop_job_providers.dart:69`); submissions list (`:262`), evidence bytes (`:264`), signature bytes (`:266`); actions: `approveJob` (`:270`), `rejectJob` (`:277`), `reopenJob` (`:284`), `recordJobReceipt` (acknowledge, `:285`), `closeJob` (`:286`) — all reason+version |
| **Publish** `:id/publish` | `publishChecklist` gate (`:268`, watched `job_publish_page.dart:346`); `publishJob(jobId,{pdfDownloadEnabled})` (`admin_api.dart:289`, called `job_publish_page.dart:100-109`); unpublish/rotate/revoke with reason dialogs (`job_publish_page.dart:221-268`); public link + copy (`:489`), QR sheet (`:324`, bytes from `jobQr` `:299`), documents list/retry (`:301-303`); publish button enabled by consent logic over taxonomy actions `publishChecklist|publish|publishJob` (`job_publish_page.dart:471-484`) |
| **Report** `:id/report` | `reportProvider.family` (`admin_providers.dart:148`); `report/retryReport/activateReportLink/revokeReportLink/setPdfDownload/reportPdf` (`admin_api.dart:172-186`); deliveries: `deliveries`, `deliveryChannels`, `sendDelivery`, `retryDelivery` (`:188-203`); entered from publish page with `?from=publish` (`job_publish_page.dart:416`) |
| **Staff** `/workshop/staff` (+`new`,`:id`) | `staffProvider` (`admin_providers.dart:103`); create technician form → `createTechnician` (`staff_create_form_page.dart:112`, api `:493`); dossier: enable/disable with reason (`admin_api.dart:537-562`, dossier buttons `staff_dossier_page.dart:237,412`), technician password reset (`:524`) |
| **Templates** `/workshop/templates` | `templatesProvider` with query/status/scope params from router (`admin_router.dart:210-216`); builder (new/edit/autoDraft `:221-236`), version view (`:240-243`); api: create/clone/saveDraft/createDraft/publish/retire (`admin_api.dart:149-213`); scope in client models `TemplateScope{platform,workshop}` (Part 1/Step 2) |
| **Master content (builder support)** | `workshopCategoriesProvider`, `publishedItemsProvider` (`admin_providers.dart:107-118`) → `/workshop/master/*` (legacy-hybrid read path, Task 3 row 9) |
| **Settings** `/workshop/settings` | Identity plate from `memberships.first.workshopName` (`workshop_settings_page.dart:28-29,161`); Language card manifest-driven, hidden if <2 languages (`:249-253`), `useLanguage` (`:274-275`); Password card → `changePassword` (`:362`) with server-code mapping `PASSWORD_CURRENT_INVALID`/`PASSWORD_UNCHANGED` (`:386-387`); Session card sign-out (`:51-52`) |
| **Notifications** `/workshop/notifications` | `notificationsProvider(bool)` (`workshop_job_providers.dart:98`); page watches `_unreadOnly` (`notifications_page.dart:158`), mark-read invalidates **both** variants (`:94-108`); shell badge = unread count (`workshop_admin_home.dart:123-130`) |

**Validation/states:** job/template forms validate client-side before api calls (exact rules **NOT VERIFIABLE** without reading each form — flagged, not guessed); publish page has explicit load-error state (`publish-load-error`, `job_publish_page.dart:384`); most screens use AsyncValue loading/error patterns (per-screen copy **UNCLEAR**).

### 3. Role and permission logic — the ORG_* collision

- **Router:** exact `Role.workshopAdmin` only (`admin_router.dart:63`); everyone else → `/unauthorized` (`:89`).
- **What ORG_OWNER/ORG_ADMIN/AREA_MANAGER hit today (double break):** (1) server would return role strings `ORG_OWNER` etc. → client `Role.fromApi` unknown → degrades to `technician` (`role.dart:10-25`); (2) even if enum existed, guard `:63` rejects anything ≠ `workshopAdmin`. Result: **all three new roles land on `/unauthorized` in this app** — confirmed by construction.
- **Shell:** destinations unconditional (Part 1 §1.2); no per-screen role checks found (grep `session.role` in workshop lib hits router + name displays only).
- **Mismatch:** `AdminApi` interface also exposes platform operations (`createUser`, `resetPlatformPassword`, `transferUser`, hierarchy, audit — `admin_api.dart:8-52`) inside the workshop app binary. Server rejects workshop tokens on platform routes, but the surface exists in code; which of these are reachable from workshop UI **UNCLEAR** (callers not traced per method).
- **Session identity:** shell + settings display `memberships.first` name (not the membership matching `Session.role`) — with gap 2, header can name branch A while role came from branch B.

### 4. Offline / cache (switch-leak analysis)

- **No offline DB** in this app (no Drift store; providers are network `FutureProvider`s). Reference taxonomy: **in-memory store** (default, `providers.dart:19-20`) — lost on cold start, unlike technician's persisted store.
- **Switch-leak surface (all verified provider shapes):** unkeyed singletons — `staffProvider`, `templatesProvider` (keyed by query params only), `notificationsProvider(bool)`, `cleanJobCountsProvider`, `workshopDashboardProvider`, `availableTemplatesProvider`; families keyed by job id / jobs query string — job UUIDs are globally unique so cross-branch *collision* is unlikely, but **stale branch data remains visible after a switch until invalidation** (autoDispose only drops when unlistened; the shell-watched `notificationsProvider` at `workshop_admin_home.dart:124-130` lives for the app's lifetime). SharedPreferences UI-message cache is tenant-agnostic (language bundles only). Secure-storage session is single-key (`session_store.dart:17`) — a branch switch that re-issues tokens must overwrite it atomically (epoch guard exists, `auth_repository.dart:43-49`).

### 5. Job lifecycle from the admin side

`DRAFT/SCHEDULED` (create via setup page) [SUPERSEDED BY technician-job-creation.md — technicians also create jobs; see JC-07 visibility] → assign (technician, version) → technician accepts/works (Part 2a) → submit → `PENDING_REVIEW` → **approve** (`:270`, triggers report generation server-side) or **reject** (`:277`) → reopen (`:284`, rejected→assigned) → acknowledge/receipt (`:285`) → close (`:286`). Publishing is a *separate* axis: publish-checklist gate → publish public link (`:289`, token + optional PDF download) → rotate/revoke/unpublish (`:291-295`). Cancel/reschedule/unassign available pre-start (api `:231-249`). Every mutating call carries `version` (optimistic lock) and most carry `reason` — server transitions verified in backend part (2d).

### 6. Reports / PDFs / public links / QR / delivery

Two server paths converge in this app: clean documents (`jobDocuments/retryJobDocument`, `:301-303`, generated Chromium PDFs) and the hybrid report endpoints (`report/retry/link/revoke/pdf-download/pdf`, `:172-186` → `WorkshopReportController`). Publish page shows documents + public link + QR image (bytes rendered, sheet `job_publish_page.dart:324`) + copy-link. Report page adds delivery: channel options, send (recipients/channel payload — exact fields **NOT VERIFIABLE** from signature alone), retry per delivery. PDF save/share mechanics (platform file savers) — **UNCLEAR** this pass (not re-read); endpoints verified above.

### 7. Localization

Same backend-bundle system as technician (Part 2a §7), with broader boot locales (en/ar/es/fr/de, `main.dart:19-25`). Language card hides itself with <2 manifest languages (`workshop_settings_page.dart:253`). Shell has a language toggle (`workshop_admin_home.dart:142-150`). RTL via `UiDirectionality` (`app.dart:41`).

### 8. Per-app config

Verified: conditional web-URL strategy (`main.dart:10-11,26`); light theme only (`app.dart:32-33`); no flavors (shared `AppEnv`, Part 2a §1); targets android/ios/web (folders, earlier audit). Pubspec dependency list, Android/iOS permission declarations for this app: **NOT VERIFIABLE** this pass (not re-read — workshop app captures no media, so camera surface is expected nil but unproven).

## LOGIC GAPS (workshop admin)

| # | Gap | Evidence | Proposed resolution (owner) |
|---|---|---|---|
| W-G1 | **TOTP lockout:** M0 flips `ADMIN_TOTP_REQUIRED`, but workshop login maps `AuthChallenge` → error only; `verifyTwoFactor` never called in this app | `workshop_login_page.dart:59-60`; grep zero calls | **M0-08 must add verify surface to workshop login before flipping the flag** (sequencing fix to M0 spec) |
| W-G2 | ORG roles double-broken: unknown enum → technician degrade, then exact-match guard → unauthorized | `role.dart:10-25`, `admin_router.dart:63,89` | M1: domain v2 roles + scope-based guard |
| W-G3 | Display name from `memberships.first` can disagree with effective role's branch | `workshop_admin_home.dart:82-84`, `session.dart:40-41` | M1: active-membership-derived identity everywhere |
| W-G4 | Index-based shell selection (`values[index]`) breaks under menu filtering | `workshop_admin_home.dart:134-135` | M1/M2: id-based selection before role menus |
| W-G5 | Unkeyed providers (staff/templates/notifications/dashboard/counts) leak stale branch data across a switch; shell-watched notifications never auto-dispose | §4 citations | M1: tenant-keyed providers + switch invalidation protocol (Part 4) |
| W-G6 | `AdminApi` mixes platform + workshop + master surfaces in one interface | `admin_api.dart:8-311` | M2: split interfaces per audience; delete unreachable platform methods from this binary |
| W-G7 | Notifications invalidation is manual twin-key pattern (`false`+`true`) | `notifications_page.dart:94-108` | M1: single keyed provider (`family` on filter is already the shape — extend invalidation helper) |
| W-G8 | Reference taxonomy in-memory only here (vs persisted on technician) — cold-start refetch, no offline | `providers.dart:19-20`, `main.dart` (no override) | M1: persist like technician (`SharedPreferencesReferenceStore`) |
| W-G9 | Publish consent gating duplicated client-side from taxonomy actions | `job_publish_page.dart:471-484` | M2: server returns `actions[]` with readiness; client renders, never recomputes |
| W-G10 | Settings identity plate assumes exactly one workshop | `workshop_settings_page.dart:28-29` | M4: settings split org/branch (Part 3 inventory) |
| W-G11 | No offline/form-state survival: reload mid-review loses context except jobs-list query (router-preserved) | `admin_router.dart:74-86` only | M2 (optional): persist draft/job-form state locally keyed by tenant |

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI; server TOTP dormant (flag off), removal
optional later. In THIS file: W-G1 = **SUPERSEDED (moot)** — the workshop
login challenge→error behaviour (`workshop_login_page.dart:59-60`) becomes
accepted permanent behaviour; no verify surface will be built. The M0-08
TOTP scope and `ADMIN_TOTP_REQUIRED` flip are removed. Kept: password policy,
lockout, M0-07 rate limiter (XFF fix), forgot-password flow.

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

§2/§5 above ("create via setup page → assign") are **INCOMPLETE**: jobs list and
record must show `source` (ADMIN|TECHNICIAN) + creator, branch admins receive a
new notification on technician-create, and Settings gains the branch toggle
“Technicians can create jobs” + per-tech override in staff dossier (JC-04/JC-07).
Review/approve/reject/reopen/publish/report/delivery flows are unchanged.
Design: `technician-job-creation.md`.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
