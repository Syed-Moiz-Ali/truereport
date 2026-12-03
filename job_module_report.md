# Job Module Deep Audit — TrueReport

**Scope:** `platform_admin_app`, `workshop_admin_app`, `technician_app`, the Java backend job/technician/template/report/media/delivery modules, and the `platform_jobs` schema/migrations.
**Method:** static, read-only code and schema inspection. No files were modified, created, deleted, or refactored.
**Verdict in one line:** the inspection data model is solid, but the end-to-end job lifecycle is not production-safe — the state model is duplicated, rejection is a dead end, public-link publication has a bypass with irreversible links, and several frontend/backend contracts disagree.

---

## 1. Executive verdict

| Axis             | Assessment                                                                                                                                                                                               |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Correctness      | **Mixed.** Happy-path create → assign → inspect → submit → approve → publish works, but revocation, rejection/rework, evidence integrity, and report accuracy are broken or inconsistent.                |
| Scalability      | **Weak in job listing/scan paths.** N+1 queries, full-table VIN decryption per row, in-memory status aggregation, and synchronous evidence/PDF processing will not hold at scale.                        |
| Maintainability  | **Poor around the lifecycle.** Two job domains, two publication paths, duplicated scoring, 1,500+ line services, dead outbox/legacy code, and contract drift.                                            |
| Complexity       | **Over-engineered in state/configuration, under-engineered in workflow.** Three overlapping status fields, configurable transitions that are not enforced, and separate reporting/job publication logic. |
| Security/privacy | **Several high-risk gaps:** public link creation outside publish, links that cannot be revoked, evidence deletion after submission, and cross-tenant evidence hash probing.                              |

The strongest parts are: tenant scoping by `workshopId`, PII encryption, optimistic locking, evidence hashing/content sniffing, immutable template snapshots, translation review gating, hashed public tokens, audit records, and the offline sync design.

---

## 2. Actual lifecycle, as implemented

| Step               | Actor                           | Endpoint / code                                             | Actual behavior                                                                                                                          | Main issue                                                                                                              |
| ------------------ | ------------------------------- | ----------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| Template authoring | Platform Admin / Workshop Admin | `PlatformTemplateController`, `WorkshopTemplateController`  | Platform templates are maker-checker; workshop templates publish directly. Both use `platform_templates` / `platform_template_versions`. | Two authoring paths, one table model.                                                                                   |
| Job creation       | Workshop Admin                  | `POST /workshop/jobs`                                       | Creates `DRAFT`, `SCHEDULED`, or `ASSIGNED` depending on schedule/technician. PII encrypted.                                             | Client marks VIN/plate/odometer/year optional; server requires most of them.                                            |
| Assignment         | Workshop Admin                  | `POST /workshop/jobs/{id}/assign`                           | Closes open assignments, inserts new assignment, sets `ASSIGNED` or keeps `IN_PROGRESS`, notifies new tech.                              | No acceptance; no old-tech notification; reason overwrites previous assignment reason.                                  |
| Acceptance         | Technician                      | **Missing**                                                 | First saved assessment implicitly starts the job (`startJob`).                                                                           | No accept/decline, no decline reason, no admin notification.                                                            |
| Execution          | Technician                      | `PUT /technician/jobs/{id}/items/{itemCode}`, evidence APIs | Assessments, issue values, measurements, photos/videos, offline sync.                                                                    | Evidence can be `UPLOADED` but never `VERIFIED`, yet count toward completion. Evidence can be deleted after submission. |
| Submission         | Technician                      | `POST /technician/jobs/{id}/complete`                       | Projects assessments into `platform_job_results`, computes score/grade, sets `PENDING_REVIEW`, writes history/outbox/notification.       | Score is recomputed again at approval, so the submitted score can change.                                               |
| Review             | Workshop Admin                  | `GET /workshop/jobs/{id}/review`                            | Returns findings, counts, score preview, allowed actions.                                                                                | Reviewer cannot open evidence or see issue values/full detail.                                                          |
| Approval           | Workshop Admin                  | `POST /workshop/jobs/{id}/approve`                          | Creates `platform_report_versions` snapshot, sets `APPROVED`, recomputes score.                                                          | Safety-cap approval can fail unless admin types a reason even when the system already has one.                          |
| Rejection          | Workshop Admin                  | `POST /workshop/jobs/{id}/reject`                           | Sets `REJECTED`, review status `REJECTED`, writes approval/history.                                                                      | **No reopen, rework, reassignment, or resubmission path. Dead end.**                                                    |
| Publication        | Workshop Admin                  | `POST /workshop/jobs/{id}/publish`                          | Creates public link, sets `PUBLISHED`, prepares evidence derivatives, generates documents.                                               | A second publication path exists in `ReportService` and bypasses all of this.                                           |
| Completion/close   | —                               | **Missing**                                                 | Job stays `PUBLISHED` forever; delivery is tracked separately.                                                                           | No `CLOSED`/archived state or delivery acknowledgement in the job lifecycle.                                            |

---

## 3. Critical and high-severity findings

### P0 — Public link can be created outside the publish workflow and then cannot be revoked

`ReportService.activatePlatform` creates an `ACTIVE` platform public link whenever consent is granted and a report version exists:

- `ReportService.java:305-327` — inserts the link directly.
- It does **not** require `job.status == APPROVED` or `PUBLISHED`.
- It does **not** set `publication_status`, `published_at`, generate documents, or prepare public evidence derivatives.
- It does **not** run the translation review gate.

This is reachable from the workshop Admin **Report** screen: `ReportPage._activate` calls `activateReportLink(jobId)` (`report_page.dart:331-346`), and the Report button is shown unconditionally on the job detail (`job_detail_review_publication.dart:125-146`).

Result:

1. An approved job can get a live public URL while still shown as `APPROVED`/`UNPUBLISHED`.
2. Evidence photos/videos have no `normalized_key`, so the public report shows no evidence.
3. Documents are not generated.
4. Arabic safety-critical translations can be published without review.

Worse, this link usually **cannot be revoked**:

- `WorkshopJobAdminService.revoke` requires `status == PUBLISHED` (`WorkshopJobAdminService.java:882-896`).
- `unpublish`, `rotate-token`, and `revoke` all require `PUBLISHED`.
- `ReportService.revoke` delegates to `workshopJobs.revoke` (`ReportService.java:334-345`), so it also fails on the `APPROVED` job.

If the admin later publishes normally, a second `ACTIVE` link is inserted (`WorkshopJobAdminService.java:824-826`). Revocation only closes `activeLink`, which is the latest link (`PlatformJobStore.java:845-849`, `WorkshopJobAdminService.java:887-890`). The first link stays active indefinitely. There is no “revoke all links” operation.

**Recommendation:** make publication a single service/command; only `APPROVED` can publish; enforce one active link per job with a partial unique index; close all links on unpublish/revoke; remove `ReportService.activatePlatform` as an independent path; have both job and report screens call the same command.

---

### P0/P1 — Evidence integrity is not enforced

Two separate problems combine:

1. **Completion accepts `UPLOADED` evidence.** `TechnicianStore.evidenceCount` counts both `UPLOADED` and `VERIFIED` (`TechnicianStore.java:668-675`), and `complete` uses that count (`TechnicianInspectionService.java:519-528`). But publish only publishes `VERIFIED` assets (`CleanEvidencePublicationService.java:42-48`).
   - A technician can upload a photo/video, skip `completeEvidence` (or have that call fail), complete the job, and pass approval.
   - The public report then excludes the asset because it is `UPLOADED`, not `VERIFIED`.
2. **Evidence can be deleted after submission.** `deleteEvidence` calls only `requireJob`, not `requireEditable` (`TechnicianInspectionService.java:747-756`). Upload/complete evidence also lack the editable guard.
   - After completion, the technician can delete evidence that contributed to the submitted result.
   - The approval checklist uses the projected `evidence_photo_count` (`WorkshopJobAdminService.java:1154-1166`), so approval can still pass.
   - The report snapshot contains evidence IDs (`WorkshopJobAdminService.java:1417`), but those assets are now deleted; the public page returns missing images/videos.

**Recommendation:** evidence lifecycle should be `PENDING → UPLOADED → VERIFIED → PUBLISHED`; completion must require `VERIFIED` or a publishable state. Freeze evidence at submission: no delete, no replacement, no completion after submission unless explicitly reopened. Reviewer evidence must be viewable from the review screen.

---

### P1 — Rejection is a terminal dead end

`REJECTED` is treated as read-only everywhere:

- Backend assignable statuses: `DRAFT, SCHEDULED, ASSIGNED, IN_PROGRESS` (`WorkshopJobAdminService.java:110-113`).
- Backend editable statuses: same set.
- `approve` only accepts `PENDING_REVIEW` (`WorkshopJobAdminService.java:690-693`).
- `assign` rejects `REJECTED` (`WorkshopJobAdminService.java:543-546`).
- Technician queue considers `REJECTED` “done” (`queue_model.dart:96-107`).
- No frontend references `REJECTED`, `reopen`, `resubmit`, or `rework` in either admin app.

The reference taxonomy even defines `REJECTED → IN_PROGRESS` for `WORKSHOP_ADMIN` (`ReferenceTaxonomy.java:432`), but the service does not implement it. The transition is shown as an allowed model on paper but has no endpoint.

**Recommendation:** rejection should be a review decision, not a terminal job state. Add `CHANGES_REQUESTED` / `reopen` that returns the job to `IN_PROGRESS` with a new revision, preserves the previous submission for audit, and notifies the technician. Item-level review comments are preferable to one free-text reason.

---

### P1 — The state model is duplicated and inconsistent

There are four overlapping state concepts:

- `platform_jobs.status`: `DRAFT, SCHEDULED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, APPROVED, PUBLISHED, REJECTED, CANCELLED`
- `review_status`
- `publication_status`
- `assessment_state`

Concrete inconsistencies:

| Case                           | Stored result                                                                          | Problem                                                  |
| ------------------------------ | -------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| `revoke`                       | `status = PUBLISHED`, `publication_status = REVOKED` (`PlatformJobStore.java:494-501`) | A revoked job still reports `PUBLISHED`.                 |
| `unpublish`                    | `status = APPROVED`, `publication_status = UNPUBLISHED`, `published_at` unchanged      | `published_at` remains set after unpublishing.           |
| `reject`                       | sets `approved_at` and `approved_by` (`PlatformJobStore.java:476-483`)                 | A rejected job shows an approval timestamp and approver. |
| `cancel` from `PENDING_REVIEW` | leaves `review_status = PENDING_REVIEW`, assigned technician, and open assignment      | Cancelled job still looks pending review and assigned.   |
| `PUBLISHED` + `REVOKED`        | `allowedActions` still offers `UNPUBLISH`, `ROTATE_TOKEN`, `REVOKE`                    | `ROTATE`/`REVOKE` fail because no active link exists.    |
| `PUBLISHED` after revoke       | `job_actions.dart` treats it as read-only, but server offers actions                   | Client/server policy drift.                              |

**Recommendation:** separate concerns cleanly:

- `status`: operational job state only (`DRAFT → OPEN → IN_PROGRESS → SUBMITTED → APPROVED → CLOSED` plus `CANCELLED`).
- `review_status`: `PENDING / APPROVED / CHANGES_REQUESTED`.
- `publication_status`: `UNPUBLISHED / ACTIVE / REVOKED` (or derive from link).
- `assignment_status`: `INVITED / ACCEPTED / DECLINED / REVOKED`.

Do not encode publication or rejection in the job `status`.

---

### P1 — Score is recomputed at approval, so the submitted score can change

- Technician completion computes score/grade and writes it to `platform_jobs` (`TechnicianInspectionService.java:503-535`).
- Workshop approval recomputes the score from results (`WorkshopJobAdminService.java:701-720`).
- The scorer reads live scoring rules and live category weights (`WorkshopJobAdminService.java:1173-1224`).

If Platform Admin changes a scoring rule, grade boundary, or category weight between submission and approval, the approved score differs from the technician’s submitted score. The list shows the old score until approval, then silently changes. The report shows the new value. This is an audit-integrity problem.

It also means the report’s `verificationHash` — `sha256(job.id + reference + score)` (`WorkshopJobAdminService.java:1514-1515`) — is not a content hash and changes indirectly with configuration.

**Recommendation:** freeze the submitted score/grade and category weight basis in the submission snapshot. Approval should accept or request changes, not silently recompute. If an override is needed, make it explicit, reasoned, and audited. Use the snapshot hash for public verification, not a synthesized hash.

---

### P1 — Reviewer cannot actually review the evidence

The reviewer screen intentionally omits evidence counts and issue values:

- `approve_score.dart:11-13`: “Evidence counts, issue values and completedAt are deliberately absent.”
- `job_detail_inspection.dart:11-13`: same.
- Backend review DTO only carries counts and `issueValuesJson`, not evidence IDs or content URLs (`WorkshopJobDtos.java:223-235`).
- There is no workshop-admin endpoint to list or view job evidence; evidence content is only exposed through technician endpoints.

So a Workshop Admin approves a safety-critical inspection from item labels, result codes, and aggregate counts — without seeing the photos/videos or structured issue values that justify the result. That is not a credible review/approval control for this product.

**Recommendation:** add reviewer evidence APIs scoped to the workshop, a review screen with photo/video thumbnails and issue values, and item-level approval/change requests. At minimum, allow opening the evidence from each finding.

---

### P1 — Encrypted VIN/plate search is broken

`platform_jobs.vehicle_vin` and `vehicle_plate` are stored encrypted (`PlatformJobStore.java:409-411`). But the list search filters on the ciphertext columns:

```sql
LOWER(vehicle_vin) LIKE ?
LOWER(vehicle_plate) LIKE ?
```

`PlatformJobStore.java:164-174`

Randomized AES-GCM ciphertext cannot match a plaintext `LIKE` pattern. Searching by VIN or plate in the UI will never find a clean job. Customer name, phone, and email are not searchable at all.

**Recommendation:** add a deterministic blind index for VIN/plate (e.g., HMAC-SHA256 normalized value) or a separate searchable last-4/plate-normalized column. Add customer search via blind indexes. Stop advertising VIN/plate search until it works.

---

### P1 — Platform Admin transition configuration is not enforced

Platform Admin can edit job transitions (gated by `TRUEREPORT_WORKFLOW_EDITING`), and the feature comment says a wrong edit changes which job actions a workshop admin may take (`platform_features.dart:12-18`). But the service only uses transitions to compute the **displayed** `allowedActions`:

- `WorkshopJobAdminService.allowedActions` reads `reference.findTransitions("job")` (`WorkshopJobAdminService.java:1271-1298`).
- Every mutating method uses hardcoded status checks (`create`, `assign`, `cancel`, `approve`, `reject`, `publish`, `unpublish`, `revoke`).
- No service method validates a requested transition against `status_transition`.

Consequences:

- Removing `PENDING_REVIEW → APPROVED` hides the button, but the API still allows approval.
- Adding `DRAFT → APPROVED` shows an action that the API rejects.
- The reference taxonomy and the service are two sources of truth.

**Recommendation:** either make the reference transitions authoritative and enforce them in one transition service, or remove the transition editor and hardcode the lifecycle in one place. Do not expose a configurable workflow that does not control behavior.

---

### P1 — Master item retirement does not stop new jobs using it

`retireItem` only marks the master item retired (`PlatformContentStore.java:462-468`). It does not retire item versions, template versions, or referencing templates. Job creation checks only template version/template status (`WorkshopJobAdminService.java:1035-1047`), and template items are loaded regardless of item status (`PlatformJobStore.java:728-757`).

So Platform Admin can retire a master item, but a still-active Workshop template containing that item continues to create new jobs with it. Whether this is intentional “pinned template” behavior or not, it is undocumented and inconsistent with the Workshop template retirement behavior, which does block new jobs.

**Recommendation:** define the policy explicitly. If retired items must stop new work, validate all pinned item versions at job creation and block with a clear reason. If published templates are immutable contracts, state that, and give Platform Admin an impact view showing which active templates/jobs still use a retired item.

---

### P1 — Job context from the template is dropped

`platform_jobs` has `vehicle_type`, `service_type`, and `scope` columns (added in `V106__technician_inspection.sql:6-9`), but `insertJob` never writes them (`PlatformJobStore.java:397-414`). The snapshot hardcodes `inspection.scope = "Inspection"` (`WorkshopJobAdminService.java:1457-1462`). Technician `JobSummaryDto` exposes `vehicleType`, but it will always be null for new jobs.

So the template’s service type/vehicle type context is not carried into the job or report. This weakens filtering, reporting, and technician context.

**Recommendation:** copy `service_type`, `vehicle_type`, and `scope` from the selected template version at creation; expose them in JobDto and JobSummaryDto; use them in the report instead of the hardcoded “Inspection”.

---

### P1 — Multiple data-integrity defects in report and job state

1. **Coverage is fabricated.** The snapshot sets `applicable = rows.size()`, `completed = rows.size()`, `notApplicable = 0`, `notChecked = 0`, `couldNotVerify = 0` (`WorkshopJobAdminService.java:1483-1489`), even though result codes include `NOT_APPLICABLE`, `NOT_CHECKED`, and `COULD_NOT_VERIFY`. The public report therefore overstates coverage.
2. **Rejection writes approval metadata.** `reject` sets `approved_at` and `approved_by` (`PlatformJobStore.java:476-483`).
3. **Cancel leaves stale state.** `cancel` does not clear `assigned_technician_id`, close the open assignment, or reset `review_status` (`PlatformJobStore.java:454-461`).
4. **Assignment history is corrupted on reassignment.** `closeAssignments(jobId, reason)` uses the new reassignment reason for the old assignment before inserting the new one (`PlatformJobStore.java:531-537`, `WorkshopJobAdminService.java:557-559`). The original assignment’s reason is lost and both rows can show the same reason.
5. **Report version is hardcoded to 1.** The snapshot writes `reportVersion = 1` (`WorkshopJobAdminService.java:1495`) instead of the actual `version_no`.
6. **`finalizedAt` is the technician completion time**, not approval time (`WorkshopJobAdminService.java:1496`), while `approvedAt` exists.
7. **`publishedAt` is empty in the snapshot** (`WorkshopJobAdminService.java:1497`), even when published.
8. **`published_at` is not cleared on unpublish/revoke**, and `review_status` is never advanced to `PUBLISHED` (publication is separate, which is fine if the model is separated, but currently it is not).

**Recommendation:** derive coverage from result codes; add `rejected_at`/`rejected_by`; clear/close assignment on cancel; separate assignment reasons; use the real version number and timestamps; use the snapshot hash as the verification hash.

---

### P1 — Arabic report and document localization is incomplete

- `PlatformJobDocumentService` generates one document per type in the job language, but the content is hardcoded English: “TrueReport Inspection Report”, “Reference”, “Customer”, “Vehicle”, “Status”, and `type.nameEn()` (`PlatformJobDocumentService.java:110-131`).
- The publish checklist message says EN and AR documents will be generated (`WorkshopJobAdminService.java:1148-1149`), but only one language is generated.
- The public report mapper always sets `dir = "ltr"` and `isRtl = false` (`ReportViewMapper.java:68-71`), even for Arabic.
- Snapshot item notes use only `notesEn`; `notesAr` is fetched but not written (`WorkshopJobAdminService.java:1413-1416`).
- Server-generated checklist/blocker messages contain only `messageEn` (`WorkshopJobDtos.ChecklistItemDto`, `TechnicianDtos.BlockerDto`); Arabic UI falls back to English.

**Recommendation:** generate documents in the supported delivery language(s), localize document labels, set RTL for Arabic, and carry `notesAr` into the snapshot. Either provide Arabic checklist/blocker messages or resolve them through the UI bundle.

---

### P1 — Job list and dashboard will not scale

`listJobs` maps every row through `jobDto` (`WorkshopJobAdminService.java:238-239`). For each row, `jobDto`:

- loads the template version,
- loads the technician display name,
- reads and decrypts **all workshop VINs** to detect duplicates,
- reads reference transitions to compute allowed actions.

That is roughly 4+ queries per job, plus an O(all workshop jobs) decryption loop per row. A 20-row page can scan and decrypt the whole job table 20 times.

`counts` loads every status into memory (`PlatformJobStore.java:221-224`). `dashboard` similarly aggregates in Java and decrypts every customer name.

The dashboard also uses UTC day buckets for a Dubai-day window: `fromDay.atStartOfDay()` (`WorkshopJobAdminService.java:267-270`) with `CAST(created_at AS DATE)` (`PlatformJobStore.java:228-244`). Jobs created between 00:00 and 04:00 Dubai are counted under the previous day.

**Recommendation:** batch-load template/technician data, compute duplicate VINs with a blind index, use SQL `GROUP BY` for counts, use `InstantTimes.dubaiDayBoundUtc` for the dashboard window, and paginate any unbounded notification/history queries.

---

### P2 — Contract drift between backend and frontend

| Contract                          | Backend                                                                                               | Frontend                                                                                             | Impact                                                                                               |
| --------------------------------- | ----------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| ReviewFinding evidence            | `int evidencePhotos`, `int evidenceVideos`, `String issueValuesJson` (`WorkshopJobDtos.java:223-235`) | `List evidencePhotos`, `List evidenceVideos`, `Map issueValues` (`workshop_job_models.dart:556-595`) | Counts are always empty/zero; issue values never display.                                            |
| Sync result                       | `List<AssessmentDto> applied` (`TechnicianDtos.java:171-173`)                                         | `_int(json['applied'])` (`inspection_models.dart:1724-1738`)                                         | Sync UI reports `0 applied` even when mutations applied.                                             |
| Create job fields                 | VIN, plate, odometer, year required (`WorkshopJobAdminService.java:1080-1095`)                        | VIN optional, plate/odometer/year optional (`wizard_form_state.dart:74-88, 100-104`)                 | A valid UI submission can be rejected by the server with field errors the user was not asked to fix. |
| Signature                         | `JobDto.signaturePresent`                                                                             | `CleanJob` does not parse it                                                                         | Job detail cannot show signature state.                                                              |
| Publish checklist documents       | `documentsReady` always `true` (`WorkshopJobAdminService.java:668-676`)                               | UI deliberately hides it                                                                             | Misleading API contract, though the UI avoids the lie.                                               |
| Checklist messages                | `messageEn` only                                                                                      | `messageAr` optional                                                                                 | Arabic UI shows English server messages.                                                             |
| Link status vs publication status | `PublicLinkDto.status` is `ACTIVE/REVOKED/PENDING`; job has separate `publicationStatus`              | Public link page maps link status through publication labels (`public_link_page.dart:53-68`)         | Status semantics are conflated.                                                                      |

**Recommendation:** generate the Dart models from OpenAPI or add contract tests. At minimum, align the review/sync DTOs and make create validation identical on both sides.

---

### P2 — Idempotency keys are not stable enough to protect retries

- Create, approve, and publish generate a **new** `Idempotency-Key` on every call (`admin_api.dart:1132-1138`, `1225-1240`, `1257-1266`).
- If the server succeeds but the response is lost, the user retrying gets a new key and a duplicate create/approve attempt.
- For publish/approve the state guard often turns this into a conflict, but the UI sees a failure even though the operation succeeded.
- Technician `_idempotencyHeaders` also generates a new key when none is supplied (`technician_api.dart:371-377`).

**Recommendation:** generate the key once per user action and reuse it across retries. Persist it with the outbox/offline operation.

---

### P2 — Evidence hash dedupe crosses tenant boundaries

`duplicateSha` checks the whole `platform_evidence_assets` table with no `job_id` or `workshop_id` filter (`TechnicianStore.java:660-666`). A technician in workshop A can determine whether a known file already exists anywhere in the system by attempting an upload. It also rejects legitimate identical images across unrelated jobs/workshops.

**Recommendation:** scope duplicate detection to the job/workshop; use a per-tenant/per-job index if dedupe is desired.

---

### P2 — Public links have no expiry and multiple links are allowed

- `platform_public_links` has no expiry column; tokens are valid until explicitly revoked.
- There is no unique constraint preventing multiple `ACTIVE` links per job.
- Only the latest active link is revocable by the service.

**Recommendation:** add `expires_at`, a partial unique index for one active link per job, and a revoke-all operation. Consider rotating tokens on a schedule and logging every access.

---

### P2 — Dead or misleading infrastructure

- **Outbox has no consumer.** `OutboxService.publish` only inserts `platform_outbox_events`; no reader/consumer exists in the repository. Job events accumulate forever and drive no email/push/automation. Either implement a dispatcher or remove the event writes.
- **Legacy job domain remains.** `inspection_jobs`, `job_assignments`, `WorkshopJobService`, and `WorkshopJobController` are still mounted and secured, with different statuses (`READY_TO_FINALIZE`, `FINALIZED`) from the clean domain. The archive page is not referenced from the current Jobs tab, so this is mostly dead API surface.
- **`InspectionFinalizedEvent` / `ReportFinalizationListener` have no publisher.** The listener can never fire.
- **`updateScorePreview` and `unassign` are unused.**
- **Duplicate migration locations** (`db/migration` and `db/migration-mysql`) increase migration and checksum risk.

**Recommendation:** delete or fully isolate the legacy domain; remove the unused outbox until a consumer exists; remove dead listeners and repository methods.

---

## 4. Role and permission assessment

| Capability                                          | Platform Admin | Workshop Admin          | Technician                        |
| --------------------------------------------------- | -------------- | ----------------------- | --------------------------------- |
| Master library, templates, references, translations | Yes            | Read/workshop templates | No                                |
| Create job                                          | No             | Yes                     | No                                |
| List all workshop jobs                              | No job screen  | Yes, tenant-scoped      | Only assigned jobs                |
| Assign/reassign                                     | No             | Yes                     | No                                |
| Accept/decline assignment                           | No             | No                      | **Missing**                       |
| Edit customer/vehicle after creation                | No             | **No UI**, API exists   | No                                |
| Reschedule                                          | No             | **No endpoint**         | No                                |
| Inspect, evidence, signature, submit                | No             | No                      | Yes, assigned + editable statuses |
| Review / approve / reject                           | No             | Yes                     | No                                |
| Reopen rejected work                                | No             | **Missing**             | No                                |
| Publish / unpublish / revoke                        | No             | Yes                     | No                                |
| View public report                                  | Token          | Token / admin report    | Token                             |
| Support/cross-tenant job view                       | **No**         | No                      | No                                |

Notable permission issues:

- The “approver must not be assigned technician” check is effectively dead because a user cannot be both `WORKSHOP_ADMIN` and `TECHNICIAN` in the same workshop. It is harmless but suggests an unclear separation-of-duties model.
- Any Workshop Admin can approve a job they created. If maker-checker is expected for jobs (as it is for Platform templates), it is missing.
- Platform Admin has no job-level support or compliance view. This may be intentional tenant isolation, but it should be documented. If support is required, add a read-only, PII-minimized, audited job search.

---

## 5. Missing functionality

1. Technician **accept/decline** an assignment, with reason and admin notification.
2. **Reopen / request changes** after rejection, with item-level comments and a new revision.
3. **Reschedule** a job after creation (`scheduledAt` is absent from PUT/PATCH DTOs).
4. **Unassign** a job (store method exists, no endpoint/UI).
5. **Edit customer/vehicle** after creation in the UI (backend PUT/PATCH exists, no client callers).
6. **Reviewer evidence viewer** and issue-value display.
7. **Signature image** in the report or a view/download endpoint; currently only a boolean is exposed.
8. **Per-job status/history timeline** endpoint.
9. Technician notification on **rejection, cancellation, unassignment, publication**.
10. **Delivery/acknowledgement** and a final `CLOSED` state.
11. Search by customer name/phone/email and working VIN/plate search.
12. Filter counts for `REJECTED` and `CANCELLED` (chips currently show no count).
13. Staff deactivation/removal and handling of their open jobs.
14. Schedule conflict/capacity checks.
15. Retention/cleanup for clean `platform_*` evidence, reports, links, notifications, and PII.
16. Public link expiry and revoke-all.
17. Proper Arabic document and public page direction.

---

## 6. UI/UX issues

- **Approval is coupled to consent in the UI only:** approve is disabled unless `consentGranted` (`approve_job_page.dart:341`), while the server only requires consent for publish. This forces the reviewer to capture public-link consent before approving, even if they may never publish.
- **Approval has no checklist preview:** the approve page shows score and findings but not the blockers/checklist; the action is enabled as long as version+consent exist (`approve_job_page.dart:315-362`). Server-side `APPROVAL_CHECKLIST_INCOMPLETE` arrives only after clicking.
- **Safety-cap reason field is optional but can block approval:** `evaluate` uses the request’s `safetyCapReason`, not the job’s existing computed reason (`WorkshopJobAdminService.java:700-714`, `1131-1133`). A safety-capped job may fail approval unless the admin manually types a reason.
- **Report/Documents buttons are always visible**, including on `DRAFT` jobs where no report version exists; they lead to errors/empty screens (`job_detail_review_publication.dart:125-146`).
- **Assignment sheet pre-selects the current technician** and enables “Reassign” (`assign_sheet.dart:38, 90-100, 180-186`); submitting unchanged produces `JOB_ALREADY_ASSIGNED`.
- **Assignment history hides dates and active/inactive state** (`job_detail_assignment.dart:108-120`), so it reads as a list of current technicians rather than a history.
- **Revoked public link page offers “Open publish checklist”** (`public_link_page.dart:151-157`), but for a `PUBLISHED`/revoked job the publish endpoint fails with “already published”.
- **Rejected jobs disappear into the technician’s “done” bucket** (`queue_model.dart:96-107`) and are read-only, so the technician has no obvious path to fix them.
- **Filter chips omit counts** for rejected/cancelled (`dispatch_queue.dart:245-258`).
- **Arabic public report is LTR** (`ReportViewMapper.java:68-71`).
- **Generic error handling for publish failures**: evidence preparation failures surface as a 500 and produce a generic message; the checklist does not preflight evidence derivatives, translation review, or document generation.
- **No edit affordance** on the job detail despite backend update support.

---

## 7. Recommended simplified production workflow

### 7.1 Target state model

Keep one job aggregate and separate concerns:

- `status`: `DRAFT → OPEN → IN_PROGRESS → SUBMITTED → APPROVED → CLOSED`, plus `CANCELLED`
  - `OPEN` covers scheduled and assigned work; no separate `SCHEDULED`/`ASSIGNED` status.
- `assignment_status`: `INVITED → ACCEPTED / DECLINED / REVOKED`
- `review_status`: `NOT_SUBMITTED → PENDING → APPROVED / CHANGES_REQUESTED`
- `publication_status`: `UNPUBLISHED → ACTIVE → REVOKED`

Do not put `REJECTED`, `PUBLISHED`, or `REVOKED` into the operational job status.

### 7.2 Target flow

1. **Template ready** — Platform Admin publishes a master template (maker-checker) or Workshop Admin publishes a workshop template.
2. **Create job** — Workshop Admin selects a published template, enters customer/vehicle, optional schedule, optional technician. Backend validates all required fields and stores template-derived `service_type`, `vehicle_type`, `scope`.
3. **Assign** — Job becomes `OPEN`; an assignment invitation is created and the technician is notified. Reassignment closes the previous assignment with a separate end reason.
4. **Accept/decline** — Technician accepts (job becomes `ACCEPTED`/`IN_PROGRESS` on start) or declines with a reason (job returns to `OPEN`, admin notified).
5. **Inspect** — Technician saves assessments and evidence. Evidence is `PENDING → UPLOADED → VERIFIED`; only verified evidence counts toward completion. No deletion after submission.
6. **Submit** — Creates an immutable **submission** containing item results, evidence IDs, score basis, category weights, signature reference, and checklist snapshot. Job becomes `SUBMITTED`; review status `PENDING`.
7. **Review** — Workshop Admin sees findings, issue values, evidence thumbnails, and any warnings. Outcome:
   - **Approve** → `APPROVED`, review `APPROVED`, report snapshot frozen.
   - **Request changes** → `IN_PROGRESS`, review `CHANGES_REQUESTED`, new revision, item-level comments, technician notified.
8. **Publish** — Only from `APPROVED`. One service creates exactly one active public link, prepares evidence derivatives, generates documents, and sets `publication_status = ACTIVE`. Translation gate runs here.
9. **Unpublish/revoke** — One command closes the active link, sets `publication_status = REVOKED` or `UNPUBLISHED`, and returns the job to `APPROVED`. No second publication path.
10. **Close** — After delivery acknowledgement or admin archive, set `CLOSED`. Keep the report immutable.

### 7.3 Commands to expose

`CreateJob`, `UpdateJob` (pre-start, versioned), `RescheduleJob`, `AssignTechnician`, `AcceptAssignment`, `DeclineAssignment`, `StartInspection`, `SaveAssessment`, `AddEvidence`, `VerifyEvidence`, `SubmitInspection`, `RequestChanges`, `ApproveInspection`, `PublishReport`, `UnpublishReport`, `RevokePublicLink`, `CloseJob`, `CancelJob`.

Each command should own its transition, version check, audit event, and notification. The reference transition table should either be the single authority or be removed.

---

## 8. Prioritized remediation plan

### P0 — before any production release

1. Consolidate public link creation into the publish command; remove `ReportService.activatePlatform` as an independent path.
2. Ensure one active link per job; revoke all active links on unpublish/revoke; add a migration/repair for existing duplicate active links.
3. Freeze evidence at submission; require `VERIFIED` for completion; block evidence delete/complete after submission unless the job is reopened.
4. Implement rejection/rework (`CHANGES_REQUESTED`) and prove the full loop with an integration test.

### P1 — next

5. Replace the triple status model with explicit `status`, `review_status`, `publication_status`, `assignment_status`.
6. Freeze the submitted score/grade or make approval recomputation explicit and audited.
7. Align create-job validation between client and server; fix ReviewFinding and SyncResult contracts.
8. Fix encrypted VIN/plate search with a blind index; add customer search.
9. Add reviewer evidence/issue-value UI and include the signature in the report.
10. Enforce or remove configurable transitions; make one source of truth.
11. Fix coverage, rejection timestamps, cancellation cleanup, assignment reasons, published timestamps, and report version.
12. Fix Arabic document generation, RTL public report, and Arabic notes.

### P2 — hardening and cleanup

13. Batch job list lookups and remove per-row VIN decryption.
14. Fix dashboard Dubai-day bucketing.
15. Scope evidence hash dedupe to the workshop/job.
16. Add token expiry and a revoke-all operation.
17. Stabilize idempotency keys per user action.
18. Remove or implement the outbox; delete legacy job endpoints/archive and dead listeners.
19. Add retention/cleanup for clean platform tables.
20. Split the 1,500-line job/technician services into use-case services with focused tests.

### Tests to add

- Full lifecycle integration: create → assign → accept → inspect → submit → approve → publish → unpublish → republish.
- Reject → request changes → rework → resubmit → approve.
- Evidence: uploaded-only cannot complete; verified evidence appears in public report; deletion after submission is rejected.
- Public link: cannot publish before approval; one active link; unpublish/revoke closes all links; report-screen path cannot bypass publish.
- Contract tests for every job/technician/report DTO against the Dart models.
- Permission tests for cross-workshop access, technician assignment scoping, and reviewer access.
- Search tests with encrypted VIN/plate.
- Arabic/RTL report and document snapshot tests.

---

## 9. Bottom line

The module has good foundations — tenant-scoped data access, PII encryption, evidence hashing, template pinning, audit, and offline sync — but the lifecycle layer is built from overlapping states and competing services. The most urgent issues are not cosmetic: a public report can be published outside the official flow, its link may be impossible to revoke, evidence can be removed after submission, rejected work cannot be reworked, and the reviewer cannot inspect the evidence they are approving.

A simplification around one job aggregate, one publication command, explicit assignment/review/publication states, immutable submissions, and one enforced transition table would remove most of the defects and reduce the codebase substantially.
