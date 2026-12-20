Status: DRAFT, last updated 2026-12-10

# Technician-created jobs — research + design

Founder requirement (2026-12-10): technicians can also create a job card and
perform it themselves. This file supersedes every "only WORKSHOP_ADMIN
creates jobs" assumption in the saved plan (wrong/incomplete statement list
at the end). Read with `logic-spec-technician-app.md`, `logic-spec-backend.md`
(jobs row), `cross-cutting-maps.md` §1.

## STEP 1 — Research findings (verified)

### 1a. Does technician-side job creation exist today? **NO.**

- Server technician routes (`technician/api/TechnicianInspectionController.java`):
  `GET /jobs:56`, `POST /jobs/{id}/accept:64`, `/decline:73`, `GET /jobs/{id}:82`,
  `/checklist:87`, `PUT items:93`, `GET summary:103`, `review:108`,
  `POST signature:113`, `complete:123`, `sync:132`, sync-conflicts `:138-151`,
  evidence init/content/complete/list `:162-213`. **No POST /jobs create.**
  Vehicle photos (`media/api/VehiclePhotoController.java:43-86`) are the only
  technician-side creates.
- Client `technician_api.dart` interface (`:8-115`) has no create method;
  no New Job screen exists in technician features (file inventory in logic spec).
- E2E tooling creates jobs as workshop admin: `tools/e2e_create_job.js:34`
  `POST /api/v1/workshop/jobs` with `assignedTechnicianId` (`:50`).
- `docs/project_brief.md:24-30`: technician jobs are "see the assigned queue,
  open a job, work item by item" — creation is workshop-side by design today.
- Search for `createJob|newJob` in technician server+client: no hits (grep-verified).

### 1b. What the admin create path does (the reusable core)

`WorkshopJobAdminService.create` (`jobs/WorkshopJobAdminService.java:522-618`, `@Transactional`):
1. `requireWorkshop(caller)` — workshopId **from token only**, WORKSHOP_ADMIN (`:1673-1678`).
2. Idempotency replay by (actor, endpoint, key) (`:527-530`, stored `:616`).
3. Validation `validateVehicle(...)` (`:535-542`, impl `:1755-1785+`): customerName/Phone required,
   email regex, VIN required + `[A-HJ-NPR-Z0-9]{17}`, make/model required, year 1900–2100,
   plate required, odometer ≥0 required, unit/transmission/fuel required, language supported.
4. Template gate `requirePublishedTemplate(workshopId, templateVersionId)` (`:543-544`, impl `:1695-1711`):
   exists scoped to workshop OR platform, status PUBLISHED + template ACTIVE, no retired items.
5. Optional technician: `requireActiveTechnician` (`:546-548`), availability `assertAvailable` (`:551-552`).
6. Duration validation (`:549-550`); consent boolean (`:553`); status = ASSIGNED if technician
   else SCHEDULED (dated) / DRAFT (`:554-555`); reference `JOB-`+8 hex from UUIDv7, unique per
   workshop, 20 retries (`reference():2577-2586`).
7. `store.insertJob` (`PlatformJobStore.java:653++`): server UUIDv7 if id null (`:654`),
   **PII encrypted** (name/phone/email/VIN/plate via `PiiCipher.encrypt`, `:666-669`),
   private-field search tokens indexed (`indexPrivateFields :677-684`, tokens `:261,301-305`).
8. `copyTemplateContext` (vehicle/service type+scope onto job, `PlatformJobStore.java:702-714`),
   `initializeAssignmentStatus` = INVITED if assigned else REVOKED (`:693-698`),
   assignment row + `JOB_ASSIGNED` notification to technician (`:604-609`),
   history row (`:610`), audit `JOB_CREATED` (`:612-614`, no PII plaintext in audit map).
9. Checklist snapshot is **lazy**: built on first technician checklist fetch
   (`TechnicianInspectionService.java:1032-1036` insertChecklist if missing,
   `TechnicianStore.java:703-711`) — job creation does NOT snapshot items.

### 1c. Technician prerequisites

- **Template listing for technicians: none.** Only workshop endpoint exists:
  `GET /workshop/template-versions/available` (`WorkshopJobAdminController.java:66-68`).
  A technician endpoint must be added (design §2).
- **Checklist pinning:** lazy snapshot (above) from `job.templateVersionId` — works for
  self-created jobs unchanged, *provided* the job row exists server-side. Offline-created
  jobs have no server row until replay (see §1d).
- **Vehicle-photo gate:** unchanged; gate is per-job on the board (Part 2a §2).
- **Accept flow:** self-created job must skip INVITED→accept. Complete() requires
  assignmentStatus ACCEPTED (`TechnicianInspectionService.java:635`) — creation must set
  ACCEPTED directly (new store path; today only INVITED/REVOKED exist, `PlatformJobStore.java:693-698`).
- **Signature/complete:** unchanged (`:551` signature, `:622-726` complete → PENDING_REVIEW).

### 1d. Offline creation (existing machinery, verified)

Tables (`offline_database.dart:26-114`, schema v1): `local_store, sync_operations,
evidence_blobs, guide_blobs, dynamic_assessments, sync_conflicts` — no workshop/user
columns (T-G1). Queue ops: `SyncOperation(id,jobId,type,payload,state,attempts,...)`
(`offline_models.dart:3-22`); replay `ORDER BY created_at ASC`
(`offline_store.dart:542-546`); dispatch switch in `SyncService._process`
(`sync_service.dart:74-84`: `assessment_clean`, `evidence_clean`, unknown→delete op).
Assessment queueing pattern to copy: `saveCleanAssessmentLocally(jobId,itemCode,request,
assessment,{idempotencyKey})` (`offline_store.dart:331-337`) with op payload built at
`assessment_screen.dart:779-802` (clientRevision=epochMillis, baseVersion, idempotencyKey
`assessment-{item}-{rev}`). Sync triggers: manual + connectivity listeners
(`bay_home_page.dart:160-169`, `assessment_screen.dart:1178-1182`).

### 1e. Authz / abuse (design constraints from code)

- Workshop/assignee must come from token + membership, never payload
  (pattern: `requireWorkshop :1673-1678`; template scoping `:1700`).
- Cross-tenant template id → `TEMPLATE_NOT_FOUND` (scoped lookup `:1700-1702`).
- Spam: no create rate limit exists today anywhere (M0-07 covers auth paths only);
  job-create needs its own limiter/meter (M3).

### 1f. Billing/org impact (design inputs)

- Meter check point already exists conceptually at create (`WorkshopJobAdminService.java:523`);
  extraction must put the check in the shared creation service so both paths hit it.
- Suspension (decision #9, 00-decisions): new jobs blocked when suspended — applies to
  online technician creates identically; offline replay semantics in §2.
- Audit: existing `JOB_CREATED` event (`:612-614`) gains `source` field; no new event type needed.

### 1g. Admin impact

- Review/approve/reject/reopen/publish/report/delivery all key off job status, not creator —
  unchanged server-side. Admins need: source badge (TECHNICIAN vs ADMIN) on jobs list/record,
  notification on technician-create (today notify() fires only to the assigned technician,
  `:607-608` — admin fan-out is new), created_by already stored (`insertJob:662`).

## STEP 2 — Design

### 2.1 Updated lifecycle (technician-created path added)

```
TECHNICIAN CREATE (new POST /technician/jobs, self-assigned, assignment=ACCEPTED)
   online ──► ASSIGNED ──► (board: vehicle-photo gate) ──► IN_PROGRESS (first item save)
   offline ─► LOCAL (Drift) ──replay──► ASSIGNED (server row + reference minted)
   rejected-at-sync ──► stays LOCAL/REJECTED with reason (editable, retryable)
...then identical: work items → summary → signature → complete → PENDING_REVIEW
   → admin approve/reject/reopen → publish/report/delivery (unchanged)
```

### 2.2 Endpoints (new/changed)

| Endpoint | Role | Request → Response | Errors |
|---|---|---|---|
| `POST /api/v1/technician/jobs` (new) | TECHNICIAN (+scope WORKSHOP) | Same payload as admin `CreateJobRequest` **minus** `assignedTechnicianId` (forced = caller; if present and ≠ caller → 400 `ASSIGNEE_FORCED`) → 201 `JobDto` (+`source:"TECHNICIAN"`) | 403 `JOB_CREATE_DISABLED` (branch toggle off / per-tech override), 403 `SUBSCRIPTION_SUSPENDED`, 402-style `JOB_LIMIT_EXCEEDED` (M3 code TBD), 422 validation (same field issues as admin `:535-542`), 422 `TEMPLATE_NOT_SELF_SERVICE`, 404 `TEMPLATE_NOT_FOUND` |
| `GET /api/v1/technician/template-versions/available` (new) | TECHNICIAN | → self-service published templates visible to caller's branch (+ platform templates flagged self-service) incl. item counts | 403 `JOB_CREATE_DISABLED` |
| `POST /api/v1/workshop/jobs` (changed) | WORKSHOP_ADMIN | unchanged payload; response gains `source:"ADMIN"` | unchanged |

Shared core: extract creation into `JobCreationService.create(caller, request, actorKind)`
used by both controllers; admin path keeps its semantics (INVITED assignment), technician
path forces self-assignment ACCEPTED. Idempotency: existing replay store keyed
(actor, endpoint, key) (`:527,616`) — technician endpoint gets its own endpoint string.

### 2.3 Tables/columns (Flyway, expand→backfill→enforce)

Next free version after V158 is V159 (M0 password-reset also proposed V159 — whoever
merges first takes V159, the other V160; confirm `ls db/migration` at implementation).

| Change | Detail |
|---|---|
| `platform_jobs.source VARCHAR(16) NOT NULL DEFAULT 'ADMIN'` + CHECK IN ('ADMIN','TECHNICIAN') | Expand: add nullable → backfill `'ADMIN'` → enforce NOT NULL+CHECK (existing rows are all admin-created per §1a) |
| `platform_template_versions.self_service_enabled BOOLEAN NOT NULL DEFAULT FALSE` | Workshop/platform opt-in per template version (who: template builder checkbox) |
| `workshops.technician_create_jobs BOOLEAN NOT NULL DEFAULT TRUE` | Branch toggle, default ON (founder decision D-J1) |
| `workshop_memberships.can_create_jobs BOOLEAN NULL` | Per-tech override; NULL = branch default. (In M1 org model this becomes branch membership column — same table) |
| `platform_jobs.created_by` | **Exists** (`insertJob:662`) — no change; technician creates stamp caller id |

Rollback: expand phase droppable; enforce rollback = backup restore (no down migrations).

### 2.4 Offline design (Drift schema v2, with T-G1)

- New table `offline_jobs(local_id TEXT PK [client UUIDv7], organisation_id, workshop_id,
  user_id, payload_json, state[LOCAL|SYNCING|SYNCED|REJECTED], server_job_id, server_reference,
  reject_reason, created_at)` — created in schema v2 migration alongside T-G1 columns on
  existing tables (one migration, one schema bump).
- Client generates job UUIDv7 locally and sends it as the job id (server `insertJob`
  accepts caller id, `PlatformJobStore.java:654`) + `Idempotency-Key: job-create-{localId}`.
  Replay is therefore naturally idempotent and dependent ops can rewrite `local_id → server id`
  (same value) deterministically.
- New op type `job_create` in `SyncService._process` (`sync_service.dart:74-84`): replayed
  before dependent ops by `created_at ASC` (queue order verified); dependent
  assessment/evidence ops referencing a REJECTED/unsynced local job are held
  (state stays PENDING_LOCAL, never sent) until create succeeds.
- Server reference (`JOB-…`, `:2577-2586`) minted at replay; local UI shows short client id until then.
- Checklist: snapshot is lazy server-side (§1c) so no client snapshot needed; BUT offline
  work needs template items — picker caches template detail (items) into Drift
  `local_store`/`guide_blobs` when browsed online. If never cached and offline: job record
  still created locally; checklist opens after first sync (honest limitation, surfaced in UI).
- Rejected-at-sync: op state REJECTED + reason stored; job stays editable locally;
  retry button re-queues; evidence/assessments stay local (never deleted).
- Over-limit replay (founder default D-J4): replay **accepted** even if over job meter
  (work already done); server flags overage, blocks *next online* creates. Suspended org:
  replay **rejected-but-retained** (`SUBSCRIPTION_SUSPENDED`) — syncs after reactivation,
  nothing deleted (extends decision #9, recorded as proposed rule for founder confirm).

### 2.5 Client screens

**Technician app (new):** `New job` action on bay home → form screen (customer name/phone/email,
VIN, make/model/year/plate, odometer+unit, transmission, fuel, preferred language, scheduled
optional, duration, consent toggle, template picker = self-service list) mirroring admin
`JobSetupPage` fields and server validation messages (same field-issue codes). States:
editing (validation inline) → submitting → online-created (navigate to board) /
offline-queued (banner “Saved on this phone”, sync icon) / rejected-at-sync (reason + Edit/Retry) /
blocked (toggle off / suspended / over-limit). Offline DB changes per §2.4; providers:
`technicianCreateJobProvider`, `selfServiceTemplatesProvider` (cached like checklist).
**Workshop app (changed):** jobs list + record show `source` badge + creator name;
new-job form unchanged; settings gains “Technicians can create jobs” toggle +
per-technician override in staff dossier; admin notification on technician-create.
**Platform app (changed):** org/branch record shows toggle state + technician-created
job counts (M2/M3 surfaces); no new top-level screens.

### 2.6 Settings defaults

Branch toggle `workshops.technician_create_jobs` default **ON**; per-tech override
`can_create_jobs` NULL=inherit. Template self-service is per template-version opt-in
(default OFF — admins explicitly enable templates techs may use).

### 2.7 Founder decisions (defaults adopted in this design)

| # | Decision | Options | Adopted default |
|---|---|---|---|
| D-J1 | Who can create | (a) all techs (b) per-tech override only (c) branch toggle only | **(a)+(c)+(b) combined**: branch default ON, per-tech override wins |
| D-J2 | Offline creation | (a) allowed (b) online-only | **(a) allowed** (§2.4) |
| D-J3 | Admin approval required | (a) none (b) approval queue before work (c) approval before publish only | **(a) none** — normal review at PENDING_REVIEW is the control point; (c) is today's flow anyway |
| D-J4 | Over-limit offline jobs | (a) accept + flag (b) reject at replay | **(a)** for meter overage; suspended-org replay rejected-but-retained (above) |
| D-J5 | Template self-service scope | (a) all published (b) opt-in per template (c) one default template | **(b) opt-in per template version** |

### 2.8 Test plan

Unit: shared creation service validation parity (admin vs tech payloads identical issues);
self-assignment forcing (payload assignee spoof → 400); template gate (unpublished/retired/
non-self-service → 422; cross-branch → 404). Integration: tech create → board → checklist
snapshot pinned → complete → PENDING_REVIEW → admin approve → publish works end-to-end;
idempotent replay (same key twice = one job); offline E2E: create+assess+evidence offline →
reconnect → single server job, ops in created order, reference minted; rejected template at
replay → local REJECTED, evidence retained, edit+retry succeeds; suspended org online create
403 while old public link still 200 (decision #9). Isolation: tech token cannot create in
other branch (no endpoint param accepted); template of other branch 404. Golden: new-job
form states (online/offline/rejected) in technician goldens.

### 2.9 Task cards (~1 dev-day each)

| ID | Module | Goal | Files to read first | Create/change | Steps |
|---|---|---|---|---|---|
| JC-01 | M1 | Shared creation core + source column | `WorkshopJobAdminService.java:515-618,1673-1711,2577-2586`; `PlatformJobStore.java:653-698` | jobs service extract, Flyway expand/backfill/enforce | Extract `JobCreationService`; admin path switches to it (behaviour-identical tests); add source column flow |
| JC-02 | M1 | Technician create endpoint + ACCEPTED self-assignment | `TechnicianInspectionController.java` (routes); `PlatformJobStore.java:693-698` | technician controller+service method; store accept-assignment init | POST /technician/jobs; force assignee; template gate incl. self_service check; audit `source` |
| JC-03 | M1 | Self-service template list + opt-in flag | `PlatformTemplateService`; template builder (platform) | `self_service_enabled` column; GET technician templates endpoint | Column + builder checkbox + endpoint scoped to branch/platform |
| JC-04 | M1 | Branch toggle + per-tech override enforcement | `tenancy` membership ent.; workshop settings/staff screens | `workshops.technician_create_jobs`, `workshop_memberships.can_create_jobs`; workshop settings UI | Defaults ON/NULL-inherit; 403 `JOB_CREATE_DISABLED` enforcement |
| JC-05 | M1 | Offline schema v2 + job_create replay | `offline_database.dart`, `offline_store.dart:331-455,538`, `sync_service.dart` | Drift v2 migration; `offline_jobs`; SyncService dispatch+id mapping | Local create op; dependent-op holding; rejected state; connectivity flush incl. creates |
| JC-06 | M1 | Technician New Job screens | `JobSetupPage` (workshop), bay home, assessment patterns | technician features/jobs/new_*; api_client getters; i18n en keys | Form+picker+states (§2.5); template detail caching for offline checklist |
| JC-07 | M2 | Admin visibility | jobs list/record; notifications | workshop list/record badges; admin fan-out notify | source badge, creator name, JOB_CREATED_BY_TECHNICIAN to branch admins |
| JC-08 | M3 | Meter/suspension enforcement | creation service; billing meters | meter check in shared creation path; replay semantics (§2.4) | Online over-limit 402-style block; suspended block; replay-accept rule |

## STEP 3 — Issues added for this requirement (detail in issue-register.md)

J-01 no tech create path exists (high) · J-02 assignment init lacks ACCEPTED (high) ·
J-03 creation logic locked behind WORKSHOP_ADMIN guard (medium) ·
J-04 offline checklist pinning/caching (high) · J-05 dependent-op mapping on replay (medium) ·
J-06 meter/suspension replay semantics (medium) · J-07 admin notification fan-out missing (medium) ·
J-08 consent capture for tech-created jobs (medium) · J-09 create-rate abuse limiter absent (medium) ·
J-10 source-column backfill assumes all existing jobs ADMIN (verified true today, re-verify Q01) (low).

## Earlier plan statements now WRONG or INCOMPLETE

- `hierarchy-and-roles.md:51` — TECHNICIAN "Existing behaviour, unchanged (assigned jobs only)": **INCOMPLETE** (now also creates own jobs).
- `cross-cutting-maps.md:13,52` — lifecycle CREATE row shows only workshop-admin create: **INCOMPLETE** (technician path §2.1).
- `cross-cutting-maps.md` §2 authz matrix — `technician/**` row lacks create; workshop/** create-only-admin implied: **INCOMPLETE**.
- `logic-spec-technician-app.md:68` (§5 lifecycle) — technician moves listed without create: **INCOMPLETE**.
- `logic-spec-workshop-admin-app.md:55` — lifecycle starts "create via setup page": **INCOMPLETE**.
- `logic-spec-backend.md:19` — jobs row describes create under WorkshopJobAdminService only: **INCOMPLETE** (shared core + technician endpoint).
- `00-decisions.md` decision #9 row — "block new jobs" for suspended orgs: now applies to technician creates too (consistent, but enforcement points expand — noted, not wrong).
- `pre-mortem.md` R-9 — "job-create latency" now includes technician creates (still accurate; scope widened).
- `M0-stabilize-secure.md` — **not affected** by this requirement (no M0 card touches job creation; hermetic tests in M0-09 will simply also cover JC endpoints later).

## FOUNDER CONFIRMATIONS (appended 2026-12-10)

- **Suspended-org offline replay CONFIRMED:** rejected-but-retained; syncs after
  reactivation (supersedes "proposed rule" wording in §2.4; JC-08 implements as-is).
- **Consent CONFIRMED:** technician records customer consent in the New job form;
  toggle is REQUIRED before submit (server rejects technician creates without
  `consentGranted=true`); admin sees consent on review. JC-06 form + JC-02 validation.
- **Rate limit added to JC-02:** per-user job-create limit default **20/hour**,
  configurable via env (name assigned in M1 spec). JC-08 meter checks are separate.
- **Template prefetch CONFIRMED:** self-service template details (incl. items) are
  prefetched into Drift whenever online (picker browse + background refresh on
  bay-home load); offline checklist works from cache, else honest limitation in §2.4 stands.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.

## Append 2026-12-16 (founder decision): automatic identifier generation

Applies to this initiative's entities: technical code/id/slug/version inputs are removed from forms
and generated server-side (see 00-decisions.md inventory). Rename/translation never regenerates ids;
existing codes preserved; clone/duplicate mints new ids for new entities only.
