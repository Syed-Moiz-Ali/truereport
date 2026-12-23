# REC-22 - Technician job lifecycle verification

Status: DONE. Branch `feat/rec-22-tech-lifecycle-verify`
(off `feat/enterprise-remediation@fbafb27d`), unmerged.

This is a verification card. It maps the founder's five-stage technician job
lifecycle to executed tests, adds the smallest genuine test for each row that
had none, and records what is still blocked. No product code was changed and no
migration was written - every lifecycle step that was reachable behaved as
specified, so there was nothing to fix.

Shorthand for paths in the matrix (repo-relative; `:NN` is the line of the
test declaration):

- `S/` = `server/src/test/java/com/truereport/`
- `T/` = `client/apps/technician_app/test/`
- `W/` = `client/apps/workshop_admin_app/test/`

Verdicts: `COVERED` (an existing executed test already pins it), `ADDED`
(no test existed; added by this card), `BLOCKED` (not testable because the
capability does not exist yet - recorded, not a failure), `FAILED` (the step is
implemented but behaves wrongly - none).

## 1. Matrix

### 1.1 (a) Assigned jobs - admin-created, accept/decline

| # | Sub-step | Evidence (file:line) | Verdict |
|---|---|---|---|
| A1 | Admin creates a job assigned to the technician; the assignment starts INVITED | `S/technician/TechnicianJobCreateHttpTest.java:484` (admin create with assignee + JOB_ASSIGNED notification); assignment init at `server/src/main/java/com/truereport/jobs/JobCreationService.java:274`; technician sees it in the bay (`T/jobs/bay_page_test.dart:283`) and the job list (`S/technician/TechnicianGuardsCoverageTest.java:407`) | COVERED |
| A2 | Technician accepts the invitation | `S/jobs/JobSecurityIntegrationTest.java:1084` (cannot mutate before accept, accept records `accepted_at`); `S/technician/TechnicianGuardsCoverageTest.java:784` (accept, re-accept idempotent, bad version 409); `T/inspection/assignment_invitation_shots_test.dart:137` (client sends job id + version once) | COVERED |
| A3 | Accept replaces the invitation with the Start gate (UI state) | `T/inspection/job_board_test.dart:562` (added: accept flips the served status, the invitation is gone and the Start panel renders) | ADDED |
| A4 | Technician declines; reason required; access removed | `S/jobs/JobSecurityIntegrationTest.java:1121` (empty reason rejected, job then 404 for the technician, reason stored); `S/technician/TechnicianGuardsCoverageTest.java:784` (decline 204, second decline 404); `T/inspection/assignment_invitation_shots_test.dart:148` (required reason, cancel, submit trims); `T/inspection/job_board_test.dart:537` (inline required reason) | COVERED |

### 1.2 (b) Self-created jobs (JC-01..06)

| # | Sub-step | Evidence (file:line) | Verdict |
|---|---|---|---|
| B1 | Create online | `S/technician/TechnicianJobCreateHttpTest.java:355`; `S/jobs/JobCreationTechnicianCoreTest.java:129`; `T/jobs/new_job_test.dart:97` (form sends and opens the job); `T/offline/offline_job_replay_test.dart:315` (online create hits the API only, nothing queued) | COVERED |
| B2 | Create offline (queued LOCAL job + `job_create` op, scoped from the session) | `T/jobs/new_job_test.dart:123`; `T/offline/offline_job_replay_test.dart:280` (local job + op rows carry the signed-in org/workshop/user, never payload values) | COVERED |
| B3 | Source is TECHNICIAN | `S/technician/TechnicianJobCreateHttpTest.java:373` (DB row `source=TECHNICIAN`), `:403` (served DTO), `:495` (admin-created stays ADMIN); REC-14 added the DTO field | COVERED |
| B4 | Self-assigned and ACCEPTED at create (bypasses the invitation) | `S/technician/TechnicianJobCreateHttpTest.java:367`; `S/jobs/JobCreationTechnicianCoreTest.java:129` | COVERED |
| B5 | Create guards: consent, spoofed assignee, wrong role, non-self-service template, idempotency | `S/technician/TechnicianJobCreateHttpTest.java:538`, `:548`, `:558`, `:644`, `:587`; `S/jobs/JobCreationTechnicianCoreTest.java:154`, `:168`; client `T/jobs/new_job_test.dart:84` (consent), `:142` (double submit creates once), `:193` (JOB_CREATE_DISABLED) | COVERED |
| B6 | Create rate limit | `S/technician/TechnicianJobCreateRateLimitHttpTest.java:133` | COVERED |
| B7 | Self-service availability (platform opt-in, branch switch, per-technician override) | `S/technician/TechnicianJobCreateHttpTest.java:653`, `:678`, `:691`, `:705`, `:719`, `:736`, `:756`; client template list `T/technician_api_http_test.dart:126` | COVERED |

### 1.3 (c) Inspection start

| # | Sub-step | Evidence (file:line) | Verdict |
|---|---|---|---|
| C1 | Explicit Start on an assigned job sets IN_PROGRESS + `started_at` server-side | `S/technician/TechnicianGuardsCoverageTest.java:895` (added) | ADDED |
| C2 | Start is refused until the assignment is accepted | `S/technician/TechnicianGuardsCoverageTest.java:895` (added: 409 `ASSIGNMENT_NOT_ACCEPTED`) | ADDED |
| C3 | Already-started Start is idempotent | `S/technician/TechnicianJobCreateHttpTest.java:392` (version unchanged); `S/technician/TechnicianGuardsCoverageTest.java:895` (added: version and `startedAt` unchanged); client: the gate closes on the served IN_PROGRESS summary (`T/inspection/job_board_test.dart:661`, API parse `T/technician_api_http_test.dart:184`) | COVERED |
| C4 | Start on a self-created job (already ACCEPTED) | `S/technician/TechnicianJobCreateHttpTest.java:392` | COVERED |
| C5 | Offline Start is blocked with a connect message (never queued) | `T/inspection/job_board_test.dart:729` | COVERED |
| C6 | Start gate: ready job locked; Start unlocks the board and only then opens an item | `T/inspection/job_board_test.dart:590` (gate matrix), `:610`, `:632`; in-progress never re-gated `:790` | COVERED |
| C7 | Start failure is retryable; 403/404 surface honest messages | `T/inspection/job_board_test.dart:694`, `:757` | COVERED |
| C8 | Offline Start queued and replayed | none - the JC-05 replay set has no `job_start` op (`job_create`/`assessment_clean`/`evidence_clean`/`vehicle_cover` only; REC-10 ledger row). The shipped behaviour is the blocked message (C5) | BLOCKED |

### 1.4 (d) Offline execution and synchronization

| # | Sub-step | Evidence (file:line) | Verdict |
|---|---|---|---|
| D1 | Offline assessment save is queued and reported as offline success | `T/inspection/item_assessment_controller_test.dart:478` | COVERED |
| D2 | Autosave arms on text and measurement edits (no silent data loss) | `T/inspection/item_assessment_controller_test.dart:525` | COVERED |
| D3 | Skip / N-A / unable states persist with their reason for replay | `T/offline/offline_skip_persistence_test.dart:69`, `:85` | COVERED |
| D4 | Evidence queued offline; drain order is assessments first, then evidence once | `T/sync/sync_service_drain_test.dart:264` | COVERED |
| D5 | Replay order: create drains first and dependents are remapped to the server id | `T/offline/offline_job_replay_test.dart:342` | COVERED |
| D6 | Dependents are held, never sent, until the create succeeds | `T/offline/offline_job_replay_test.dart:375` | COVERED |
| D7 | Pin hash: a sync mutation carrying another pin hash is rejected and retained | `S/technician/SnapshotPinGuaranteesIntegrationTest.java:445` | COVERED |
| D8 | Pin hash: offline replay pins from the captured version after retirement | `S/technician/SnapshotPinGuaranteesIntegrationTest.java:513` | COVERED |
| D9 | Rejected-retained: a suspended-org replay is rejected but kept and syncs after reactivation; a rejected queue counts as pending work, not synced | `T/offline/offline_job_replay_test.dart:412`, `:527` | COVERED |
| D10 | Conflict keeps the record with both payloads; use-server drains | `T/sync/sync_service_drain_test.dart:298`; `T/sync/conflict_preservation_test.dart:160` | COVERED |
| D11 | Retry after an interrupted upload resumes without duplicating evidence | `T/sync/sync_service_drain_test.dart:339` | COVERED |
| D12 | Backoff persists across restart, is capped and honours 429 Retry-After | `T/offline/sync_backoff_persistence_test.dart:90`, `:145`, `:169` | COVERED |
| D13 | Vehicle cover: offline capture queues, uploads once, 4xx is rejected with its reason | `T/offline/vehicle_cover_test.dart:166`, `:193`, `:222` | COVERED |
| D14 | Rejected evidence keeps its server reason across restart; sync 4xx retires the op, network failure retries | `T/offline/evidence_rejection_persistence_test.dart:120`, `:178`, `:196` | COVERED |
| D15 | Storage lifecycle: quota/eviction, post-confirm cleanup keeps the report snapshot, orphan sweep | `T/offline/storage_lifecycle_test.dart:103`, `:225`, `:286`, `:309` | COVERED |
| D16 | Sign-out keeps the queue and evidence for the same account | `T/offline/offline_scope_test.dart:207`, `:280` | COVERED |

### 1.5 (e) Completion and workshop review

| # | Sub-step | Evidence (file:line) | Verdict |
|---|---|---|---|
| E1 | Summary/review blockers (server and client) | `S/technician/TechnicianGuardsCoverageTest.java:590`; `T/review/summary_screen_test.dart:387`, `:645` | COVERED |
| E2 | Signature rules, capture and retry | `S/technician/TechnicianGuardsCoverageTest.java:609`; `T/review/signature_screen_test.dart:251`, `:305` | COVERED |
| E3 | Submit -> PENDING_REVIEW | `S/technician/TechnicianGuardsCoverageTest.java:874`; `S/jobs/JobSecurityIntegrationTest.java:855`; client `T/review/summary_screen_test.dart:593` (completes -> completed route), `T/review/completed_screen_test.dart:222` (pending review shown) | COVERED |
| E4 | Complete replay is idempotent | `S/technician/TechnicianGuardsCoverageTest.java:874` (second complete returns the same score) | COVERED |
| E5 | Reject with reason + item comments reaches the technician | `S/jobs/JobSecurityIntegrationTest.java:855`; `S/jobs/WorkshopJobAdminGuardsCoverageTest.java:349`; `W/jobs/job_review_test.dart:345` (desktop) and `:465` (phone) | COVERED |
| E6 | Reopen -> rework -> resubmit keeps revision 1 immutable and creates revision 2 | `S/jobs/JobSecurityIntegrationTest.java:855` | COVERED |
| E7 | Approve (never by the assigned technician; version checked) | `S/jobs/JobSecurityIntegrationTest.java:855`; `S/jobs/WorkshopJobAdminGuardsCoverageTest.java:325`; `W/jobs/job_review_test.dart:279` | COVERED |
| E8 | Consent gate then publish (ACTIVE public link, documents generated) | `S/jobs/JobSecurityIntegrationTest.java:1201` (CONSENT_REQUIRED before consent); `S/jobs/WorkshopJobAdminGuardsCoverageTest.java:422`; client paths/idempotency `W/admin_api_http_test.dart:684`, `:714` | COVERED |
| E9 | Publication cannot bypass approval | `S/jobs/JobSecurityIntegrationTest.java:697` | COVERED |
| E10 | One flow crossing the stage boundary: complete -> workshop approve -> consent -> publish | `S/technician/TechnicianGuardsCoverageTest.java:895` (added) | ADDED |

## 2. Totals

**45 rows -> 40 covered by existing suites, 4 added, 1 blocked, 0 failed.**

The four added rows come from two new tests (the smallest honest unit):

- Server: `S/technician/TechnicianGuardsCoverageTest.java:895`
  `assignedJobLifecycleFromInvitationToPublishedReport` - one HTTP flow over
  a fresh admin-created invitation: Start refused while INVITED (C2),
  accept, explicit Start -> IN_PROGRESS + `startedAt` and a second Start is a
  no-op (C1/C3), every item assessed with evidence, signature + complete ->
  PENDING_REVIEW, workshop approve, consent, publish -> ACTIVE link (E10).
  The existing per-item assessment loop and the signature/complete step were
  extracted into `assessEveryItem()` / `signAndComplete(...)` so the existing
  `completeHappyPathThenJobIsNotEditable` and the new flow share them.
- Client: `T/inspection/job_board_test.dart:562` - accepting the invitation
  re-reads the checklist and replaces the invitation with the Start gate
  (A3). The mount helper gained an optional reloading checklist provider; no
  existing test changed.

## 3. Residual gaps

- **Offline Start cannot be queued (C8, BLOCKED).** The replay set has no
  `job_start` operation, so Start needs a connection; offline shows the
  connect message (C5). This is the REC-10 recorded gap, not a regression.
- **No staging/browser journey.** This matrix is unit/widget/golden and HTTP
  integration level; a real-device/staging walk-through still waits on the
  M6-03 host.
- **The E2E flow covers the assigned origin.** The self-created origin is
  covered up to Start (B1-B7, C4); completion after Start is origin-agnostic
  (the same technician service and store run for both), so it is not
  duplicated in the E2E.
- **Shared-DB pollution** in the full server run is the documented
  environment issue (see the ledger notes), not a lifecycle failure.

## 4. Verification (this branch)

- `server` with secrets loaded from the gitignored `server/.env.local`:
  `mvn -B verify` - see section 4.1 (full suite; documented shared-DB
  pollution failures excluded and reported).
- Targeted: `mvn -B test -Dtest=TechnicianGuardsCoverageTest` - **10/10 pass**
  (the whole class, including the refactored happy path and the new E2E).
- `client`: `flutter analyze --fatal-infos` -> **No issues found** (workspace).
- `client/apps/technician_app`: `flutter test` -> see 4.2.
- repo: `npm run gate` -> see 4.3.

### 4.1 Full server suite

`mvn -B verify` -> **1374 run / 0 failures / 1 error / 37 skipped**. The single
error is the documented shared-DB pollution
(`EntitlementEnforcementIntegrationTest.jobMeterIncrementsWithTheCreateAndNotWithARejectedOne`,
"the monthly job limit is reached" - the shared local database carries other
suites' subscriptions), not a lifecycle failure: **1373 run / 0 failures / 0
errors / 37 skipped excluding it**. The technician classes are green inside
the same run (`TechnicianGuardsCoverageTest` 10/10 including the new E2E,
`TechnicianJobCreateHttpTest` 22/22, `TechnicianJobCreateRateLimitHttpTest`
1/1, `TechnicianSkipStatesTest` 1/1, `TechnicianConflictResolveTest` 1/1,
`SnapshotPinGuaranteesIntegrationTest`, `JobSecurityIntegrationTest`,
`WorkshopJobAdminGuardsCoverageTest`). `mvn jacoco:check@check` on that run's
data: **all coverage checks have been met**.

### 4.2 Technician app suite

`flutter test` -> **770/770 passed** (769 baseline + the 1 new
`job_board_test` widget test), goldens included, no golden changed.

### 4.3 Repo gate

`npm run gate` -> **PASS (no new findings vs baseline, 0 findings)**.

## 5. Rollback

No migration and no product code changed. The branch is two test files, this
document, the ledger row and one PROGRESS.md line. Rollback = revert the
branch.
