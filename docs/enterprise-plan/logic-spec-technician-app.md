Status: DRAFT, last updated 2026-12-10

# STEP 3A — COMPLETE LOGIC SPECIFICATION

> **CORRECTIONS (from Part 2b verification reads, superseding gaps below):**
> - **T-G3 RESOLVED:** auto-sync on reconnect DOES exist — `bay_home_page.dart:160-169` listens to `connectivityProvider` and calls `syncAll()` on offline→online; `assessment_screen.dart:1178-1182` flushes queued evidence on reconnect.
> - **T-G9 RESOLVED:** replay order is defined — `ORDER BY created_at ASC` (`offline_store.dart:545`).
> - **T-G8 STILL OPEN:** iOS `Runner/Info.plist` has no camera/photo/mic usage strings (grep-verified); whether builds inject them is NOT VERIFIABLE statically.
> - Technician 2FA RESOLVED: removed; `AuthChallenge` → `unsupportedStep` error (`technician_sign_in_page.dart:15,60-61,134`).

## Technician app — `client/apps/technician_app`

### 1. Startup and session logic

**Boot order** (`lib/main.dart:11-44`): `WidgetsFlutterBinding.ensureInitialized()` → `await AppEnv.load()` (`:14`) → `initializeDateFormatting('en'|'ar')` only (`:16-19`) → `usePathUrlStrategy()` web URLs (`:21`) → `createUiMessageStore()` (`:22`) → `ProviderScope` overrides (`:24-40`): UI-message store, UI fetcher, `referenceApiProvider` bound to `apiClientProvider`, `referenceStoreProvider = SharedPreferencesReferenceStore()` (taxonomy persisted on-device, `:37-39`) → `TechnicianApp`.

**Env** (`packages/auth/lib/src/app_env.dart`): priority `--dart-define=API_BASE_URL` > `app.env` file (`packages/auth/app.env` then `app.env`, `:57-59`) > `http://localhost:8080` (`:27`); `APP_ENV` ∈ dev|staging|prod string (`:30,36-40`), default `dev`. `assertConfiguredForRelease()` exists (`:79-84`) but is **never called** (grep-verified zero call sites) — a prod build pointing at localhost silently works over cleartext.

**Session restore** (`packages/auth`): `authControllerProvider` = `AsyncNotifierProvider<AuthController, Session?>` (`auth_controller.dart:46-50`). `build()` wires `client.tokenRefresher = repository.refreshAccessToken` and `client.onUnauthorized` → `signOut()` unless restoring (`:79-87`), then `repository.restore()` (`:91`). Restore (`auth_repository.dart:51-117`): read secure storage (`SecureSessionStore`, key `truereport.session`, `session_store.dart:13-17`); unreadable → signed-out (`:56-61`); unparseable/incomplete (empty tokens) → clear + signed-out (`:68-82`); else set `api.accessToken`, `GET /auth/me` with 20s timeout (`:84-89`): success → re-read newest stored session (transparent refresh may have rotated it, `:110-116`); timeout → **keep session** (`:90-92`); 401 → clear + signed-out (`:94-99`); other failure (offline) → **keep session** (`:101-106`). Epoch guard prevents a stale restore wiping a newer sign-in (`:43-49,62,110`).

**Token refresh** (`api_client.dart`): on 401 (non-anonymous path, `:387`), single-flight `_refreshOnce()` dedupes concurrent 401s (`:131-134,446-447`), 15s refresh timeout (`:95`), retry once with `_retryFlag` (`:136,395-411`); second 401 → `onUnauthorized` once (`:112,437-447`). Refresher (`auth_repository.dart:181-205`): reads stored refresh token, `POST /auth/refresh`, persists new session JSON, returns access token; any failure → null → client signs out. Sign-in (`:119-145`): `POST /auth/login {email,password}` → `requiresTwoFactor` → `AuthChallenge` else persist session + set token (`:226-241`). **Technician UI has no 2FA surface** (sign-in page files `features/auth/signin/*`).

**Forced logout paths:** double-401 → `AuthController.signOut()` (`auth_controller.dart:145-163`): state=null immediately, best-effort server logout, always clear local store (fallback clear in catch `:154-162`). UI-message bootstrap auth failure → signOut (`lib/app.dart:54-58`). **Sign-out never touches the offline Drift DB** (verified).

**Offline start:** app opens cached/session-kept state offline (restore keeps session on network failure, above); jobs/checklist fall back to Drift only on network failure (§2). Router guard treats restore-error as signed-out (`technician_router.dart:64-73`).

### 2. Feature modules end-to-end

API surface (`lib/src/technician_api.dart:8-115` interface; impl `:125-399`): `technicianJobs`, `technicianJob`, `acceptAssignment(id,version)`, `declineAssignment(id,version,reason)`, `cleanChecklist`, `saveAssessment`, `summary`, `cleanReview`, `submitSignature`, `completeJob`, `sync`, `syncConflicts`, evidence init/upload/complete/list/content/delete, vehicle-photo get/init/upload/complete/content/delete, notifications page + mark-read.

| Module / screen | Data flow & provider | States |
|---|---|---|
| **Sign-in** `features/auth/signin/technician_sign_in_page.dart` | `authControllerProvider.signIn` → router guard lands `/jobs` on `Role.technician` | loading (`AsyncLoading`), error rethrown to UI (**NOT VERIFIABLE** exact widgets) |
| **Jobs bay** `/jobs` (`features/jobs/bay_home_page.dart`, `bay_board.dart`, `queue/queue_model.dart`) | `technicianJobPageProvider` (`technician_providers.dart:67`): fetch → `saveCleanJobsPage` (`:79`); on network failure only → `loadCleanJobsPage` (`:81-85`). Day buckets per invariants doc; status verbs from `queue_model.dart:98-128` (see §5). Accept/decline via `assignment_invitation.dart` + api (`:142-160` style, version-guarded) | loading/empty/error per provider AsyncValue (**UNCLEAR** exact empty copy) |
| **Job board + vehicle-photo gate** `/jobs/:id` (`features/inspection/job_board_page.dart:134,269`) | `vehiclePhotoProvider` (`technician_providers.dart:131`); gate blocks assessment until cover photo exists; photo-service error renders deck with retry banner (invariants #3, `docs/invariants.md:10` — code not re-read this pass, **NOT VERIFIABLE** fresh) | gate / deck / error-retry |
| **Assessment** `/jobs/:id/items/:itemCode` (`assessment_screen.dart`) | Online: `saveAssessment` with `baseVersion` + `clientRevision = epochMillis` (`:693-694,707`). Network failure (`isNetworkFailure`, `:732`): `saveCleanAssessmentLocally` + queue op with idempotency key `assessment-{itemCode}-{clientRevision}` (`:779-802`). Evidence via `EvidenceUploadQueue` (`:215,243`) | saved-on-phone until `RECEIVED` (per invariants #6); conflict state (§4) |
| **Evidence capture** (`evidence_capture_service.dart`, `evidence_validation.dart`) | `image_picker`/`file_picker` → mime resolve (`:76-81`) → validation (below) → sha256 (`:231,253`) → upload queue | §4 lifecycle |
| **Summary** `/summary` (`features/review/summary_page.dart`) | Blockers list computed incl. signature blocker (`:177-219,358-402`); complete → `completeJob` (`:437-462`) | blockers→signature route (`:402` push) |
| **Signature** `/signature` (`signature_screen.dart`) | Custom pad (`signature_pad.dart` undo/clear `:124-131`); fingerprint-keyed idempotency UUID v7 regenerated when drawing changes (`:209-215`); `submitSignature{signatureBase64}` (`:215-224`) | required-signature helper/error note (`signature_view.dart:244-259`) |
| **Completed/signoff** `/completed`, `signoff_screen.dart` | terminal read-only (server `JOB_NOT_EDITABLE` per invariants #8 — backend verified in later part) | — |
| **Sync** `/sync`, `/sync/conflicts/:id` (`features/sync/*`) | `syncServiceProvider.syncAll()` manual buttons (`sync_screen.dart:29`, `bay_home_page.dart:162`, `assessment_screen.dart:571`); conflicts list/resolve screens | pending/failed/conflict counts (`SyncQueueStatus`, `offline_models.dart:81-90`) |
| **Inbox/Profile** `/inbox`, `/profile` | `technicianInboxProvider`, `technicianNotificationsProvider` (`technician_providers.dart:369-375`); profile shows `memberships.first.workshopName` (`profile_page.dart:27-30`), language selector, sign-out (`:167`) | — |

**Validation rules (evidence, client-mirrored):** photo mimes exclude PNG per comment (`evidence_validation.dart:3-5`), min photo 640×480 (`:76-77`), vehicle photo ≤8MB (`:50`) 640×480 (`:51-52`), photo ≤20MB (`:69`), video ≤15MB (`:73`, comment cites 16MB tunnel limit `:70-72`), video duration 5–11s (`:79-82`), video mimes mp4/webm/quicktime (`:54-57`). **Server is authoritative** (client comment says rules “mirror TechnicianInspectionService exactly”, `:3`) — server values verified in backend part.

**Caching/lifetime:** jobs page, checklist, per-item evidence cached in Drift on success, served only on network failure (providers `:79-111,189-195`), **no TTL found** — cached data lives until next successful fetch (staleness window **NOT VERIFIABLE** beyond that). Reference taxonomy in SharedPreferences (`main.dart:37-39`); ETag/expiry **NOT VERIFIABLE** this pass. UI-message bundles cached in SharedPreferences (`ui_message_cache.dart:32-57`).

### 3. Role and permission logic (technician app)

- UI: router admits **only** `Session.role == technician` (`technician_router.dart:48`); role = highest-privilege membership (`session.dart:18-32`) ⇒ a user who is technician in branch A + workshop-admin in branch B gets `workshopAdmin` and is **rejected** by this app (contradiction with the session comment's intent — see LOGIC GAPS).
- Server: technician endpoints require TECHNICIAN JWT role + assignment scoping (backend part will cite); client sends only the JWT (single `wid` claim) — all scoping is server-side, client passes job ids in paths.
- No in-app permission checks beyond the router (grep-scoped, Part 1).

### 4. Offline and sync logic

**Queue structure** (Drift schema v1, `offline_database.dart:21,26-114`): `local_store` (key/value KV), `sync_operations` (id, job_id, type, payload JSON, state, attempts, last_error, timestamps; index `(job_id,state)`), `evidence_blobs` (bytes BLOB + sha256 + state + capture metadata), `guide_blobs` (job_id,item_id PK), `dynamic_assessments` (job_id,item_code PK, client/base revisions, state), `sync_conflicts` (client/server revisions + both payloads). **No workspace/user columns anywhere** (verified Step 2). Models: `SyncOperation`, `LocalEvidence`, `SyncConflictRecord` (`offline_models.dart:3-120`).

**Replay** (`offline/sync_service.dart:25-84`): `syncAll()` iterates `pendingOperations()` in store order (order guarantee **NOT VERIFIABLE** — SQL ORDER BY not read), skips `CONFLICT` ops (counted, `:31-34`), sets `SYNCING`, dispatches by type: `assessment_clean` → `POST /sync` with one mutation (`:86-97`); `evidence_clean` → evidence flow (`:120-175`); unknown type → op deleted (`:80-83`). **No automatic trigger on reconnect verified**: `connectivityProvider` exists (`technician_providers.dart:44`) but `syncAll` callers are manual screens only (§2). Whether a connectivity listener elsewhere calls it: **NOT VERIFIABLE** (grep found only 3 call sites).

**Conflicts:** HTTP 409 or error code containing `CONFLICT`/`VERSION` → op state `CONFLICT`, attempts+1 (`:40-51`); sync-response conflicts recorded per item (`recordSyncConflict`, `:98-115`) then thrown as `SYNC_CONFLICT`, with the op left for the conflicts screen. Other failures → `FAILED` attempts+1 (`:52-69`). **No backoff/jitter in SyncService** (immediate retry next manual sync; attempts counter only). Resolution flow (`/sync/conflicts/:id`, `POST .../resolve` api) — screen logic not fully read: **NOT VERIFIABLE** beyond routes/api.

**Evidence lifecycle:** capture (`evidence_capture_service.dart`) → validation (§2) → `EvidenceUploadQueue` sequential per item (`evidence_upload_queue.dart:130-142`, stages required→capturing→uploading→complete/queued/cancelled/failed `:13-20`): online attempts ≤maxAttempts with `_firstBackoff/_secondBackoff` waits (`:336-341`, numeric values **NOT VERIFIABLE**), non-retryable/network → `_queueOffline` → `store.queueEvidence` (`:442-476`) = outcome `queued`. Replay (`sync_service.dart:120-175`): dedupe by sha256 against server list (`:130-134`), init with idempotency key `evidence-{evidenceId}` (`:153`), skip upload if already `VERIFIED` (`:155`), upload bytes, complete, mark received.

**Survives sign-out:** everything (no clear path — §1). **Storage keys:** DB name `truereport_offline` (`offline_database.dart:9`; web = Drift WASM worker `:10-13`). **Lifetime:** until sync success, manual delete (`deleteLocalEvidence`, `offline_store.dart:180`), or conflict resolution; no expiry found.

### 5. Job lifecycle as the app sees it

Status strings are untyped literals in client models. > SUPERSEDED BY technician-job-creation.md — this section's "Who moves what" gains technician job creation (JC-02/JC-06); lifecycle diagram there §2.1 governs. Queue semantics (`features/jobs/queue/queue_model.dart:89-128`): terminal/done bucket = `PENDING_REVIEW, APPROVED, PUBLISHED, CLOSED, CANCELLED, COMPLETED, REJECTED` (`:98-105`; `isCancelledJob` `:89`); verbs: `IN_PROGRESS`→continue (or finish if all items assessed `:119-122`), `ASSIGNED|SCHEDULED|DRAFT`→start (`:123-126`), else view. Who moves what (client side): accept/decline (technician, version-guarded `acceptAssignment/declineAssignment`), item save (technician), signature submit (technician), complete (technician, from summary), sync (technician). Approve/reject/publish/cancel are workshop-admin moves (§2b will cite). Completed/finalised jobs are read-only in UI (server `JOB_NOT_EDITABLE` — backend part). Side effects are server-side (report generation, notifications, deliveries — backend part); client observes via notifications inbox + job status refresh.

### 6. Reports / PDFs / public links / QR / delivery (technician view)

Technician app **does not render PDFs, QR, or public links**: its flow ends at submit signature + complete (`submitSignature`/`completeJob`, §2). `summary`/`cleanReview` payloads feed the on-device summary screen only. Any report viewing in technician app: **NOT FOUND** by api surface (`technician_api.dart` has no report/pdf methods). Full report/public-link flow is documented in workshop + backend parts.

### 7. Localization

- Strings are **backend-owned**: manifest + bundle per client (`GET /api/v1/i18n/ui-messages/{client}/manifest|bundle`, `ui_message_api.dart:47-62`); **Flutter ships no English fallback — unresolved key renders empty string** (`remote_english.dart:5-6`). App title via `TechnicianKeys.appTitleTechnician` (`app.dart:32-33`).
- Bootstrap gate: `UiMessageBootstrap` blocks first paint until bundle resolves, skeleton loader, retry offered (`backend_language_selector.dart:159-243`); auth failure during bootstrap → signOut (`app.dart:54-58`).
- Cache: SharedPreferences store (`ui_message_cache.dart:32-57`) — chosen language + catalogs survive reload (`main.dart:22-27` overrides).
- RTL: `UiDirectionality` driven by manifest language direction (`ui_directionality.dart:9,28`), applied app-wide (`app.dart:44`).
- Language switching: manifest-driven selector (`backend_language_selector.dart:17,49-59`); `Accept-Language` + `X-Client` synced to shared ApiClient (`api_language_sync.dart:7-16`, watched in `app.dart:19`).
- **Gap:** `initializeDateFormatting` only for `en`,`ar` (`main.dart:16-19`) while backend can advertise more languages — date symbols for other locales **UNCLEAR** (falls back how? not determined).

### 8. Per-app config

- **Deps** (`pubspec.yaml:35-42`): drift 2.35.3 + drift_flutter, connectivity_plus, image_picker, video_compress ^3.1.4 (hosted — vendored-vs-hosted resolution **UNKKNOWABLE statically**, Step 2), file_picker, video_player, shared_preferences, crypto. No geolocator (GPS **NOT FOUND**, verified earlier).
- **Permissions:** AndroidManifest declares only `INTERNET` (`:3`) in this grep; camera/photo permissions come from plugin manifest merging — **NOT VERIFIABLE** statically. iOS plist grep for `NSCamera|NSPhoto|NSMicrophone` returned **no hits** this pass — COMPLIANCE RISK flagged in LOGIC GAPS (plugin may inject, or iOS builds crash on camera; who: build-and-run on iOS).
- **Flavors:** none (no `productFlavors`; env = `APP_ENV` string + dart-defines, §1). **Build targets:** Android, iOS, web (folder-verified earlier); no desktop folders.
- **Web:** path URL strategy (`main.dart:21`), Drift WASM worker (`offline_database.dart:10-13`), cleartext allowed in release (`AndroidManifest.xml:8` — Android only).

## LOGIC GAPS (technician)

| # | Gap | Evidence | Proposed resolution (owner) |
|---|---|---|---|
| T-G1 | Offline DB has no user/workshop scoping; survives sign-out → next user on shared device inherits prior user's queued evidence/assessments | `offline_database.dart:26-114`; signOut clears session only (`auth_controller.dart:145-163`) | M1: add org/workshop/user columns (schema v2), partition queue; wipe on account change, scope on branch switch (Part 2 §5 decision) |
| T-G2 | `Session.role` (max privilege) vs router exact-match ⇒ tech+admin users locked out of technician app | `session.dart:18-32` vs `technician_router.dart:48` | M1: per-app guard checks *active membership role*, not global max (JWT v2 `scope` claim) |
| T-G3 | No automatic sync on reconnect (manual buttons only, as far as grep shows) | `syncAll` callers §4 | M1: connectivity-triggered sync with debounce — decide explicitly, test offline→online |
| T-G4 | SyncService has no backoff; attempts counter only | `sync_service.dart:52-69` | M1: bounded exponential backoff persisted in op row (attempts + nextAttemptAt) |
| T-G5 | Unresolved i18n key renders **empty string** (no fallback) | `remote_english.dart:5-6` | M1/M4: fallback to en bundle for missing keys (backend catalog completeness check in CI) |
| T-G6 | Date formatting initialised for en/ar only | `main.dart:16-19` | M1: initialise for every manifest language at bootstrap (or lazy per-locale) |
| T-G7 | Cached jobs/checklist/evidence have no TTL; serve-stale only on network failure, forever | `technician_providers.dart:79-111` | M1: TTL + `savedAt` surfaced in UI (“offline copy from …”) |
| T-G8 | iOS camera/photo usage descriptions NOT FOUND by grep | §8 | M0/M1 verification build on iOS; add plist keys if plugin doesn't inject |
| T-G9 | Replay order of `pendingOperations()` unverified (SQL order not read) | `offline_store.dart:538` | M1: assert ORDER BY created_at in store; test sequence with dependent ops (evidence before assessment referencing it) |
| T-G10 | Release guard (`assertConfiguredForRelease`) unwired; cleartext on | `app_env.dart:79`, manifest `:8` | M0-08 (already specced) |

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI; server TOTP dormant (flag off), removal
optional later. In THIS file: technician `unsupportedStep` handling
(`technician_sign_in_page.dart:15,60-61`) is **confirmed permanent** — no
technician TOTP UI will ever be built under the current plan. Nothing else in
this spec changes; password policy, lockout, rate limiting and sync logic are
unaffected.

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

§2 API surface and §5 lifecycle above are **INCOMPLETE**: add New Job flow
(form + self-service template picker, offline queueing via new Drift
`offline_jobs` table + `job_create` op, rejected-at-sync state) per
`technician-job-creation.md` JC-05/JC-06 (module M1). Self-created jobs skip
accept (assignment ACCEPTED at create); vehicle-photo gate, signature and
complete flows unchanged. No statement above about existing screens changes.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
