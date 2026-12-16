Status: DRAFT, last updated 2026-12-10

# PART 2e — Cross-cutting maps

## 1. Job lifecycle state diagram (text)

Statuses are string literals in server stores/services and client models (no
shared enum). Publication (`PUBLISHED`) is an overlay axis on approved jobs,
not a job-status replacement (evidence: consent/unpublish code maps
`PUBLISHED` back to `APPROVED`, `WorkshopJobAdminService.java:924,1515,1522`).

```
CREATE (workshop admin, POST /workshop/jobs — WorkshopJobAdminService.java:523)
> SUPERSEDED BY technician-job-creation.md — technician-created path added (POST /technician/jobs, self-assigned ACCEPTED, offline-first); see §2.1 there.
  |-- no technician ------> SCHEDULED
  '-- with technician ----> ASSIGNED            (:554)
                                |
        accept (technician)     v
                          IN_PROGRESS  <-------- reopen (admin, REJECTED only :1287->1301)
                                |  ^                    |
        decline (technician) ---'  |                    |
        (assignmentStatus=DECLINED :518,535;         |
         job target status UNCLEAR)                   |
                                | complete (technician, accepted only :635)
                                v
                        PENDING_REVIEW   (history insert :722-723; score/grade stored :720)
                           |         |
              approve -----'         '----- reject (reason , :1226-1272)
                   v                             v
               APPROVED                       REJECTED
                   |        \                     |
                   |         \-- acknowledge (receipt, :1313; only APPROVED :1318)
                   |                              |
                   +---- close (:1343) ---------->+---> CLOSED (status seen :966)
                   |
                   +-- publish (public link, :1403; requires APPROVED :1415,1431)
                   |     => publication=PUBLISHED (overlay)
                   |     unpublish (:1497, reason) / revoke (:1532) / rotate token (:1567)
                   |
        cancel (admin, from non-terminal :946-953) ---> CANCELLED (:974)
        reschedule (admin, pre-start only :854) ------> stays SCHEDULED/ASSIGNED (dates change)
        assign/unassign (admin, editable states :740,763,786)
```

Editable by technician: `ASSIGNED`, `IN_PROGRESS` (`technician/TechnicianInspectionService.java:121`).
Terminal-ish client bucket: `PENDING_REVIEW, APPROVED, PUBLISHED, CLOSED, CANCELLED, COMPLETED, REJECTED`
(`technician_app/.../queue/queue_model.dart:98-105`) — note **`COMPLETED` appears client-side but the
server complete transition lands on `PENDING_REVIEW`**; whether `COMPLETED` is a real server status or
legacy/report vocabulary is **UNCLEAR** (see X-G2).

| Transition | Endpoint (server) | Role | Screen (client) | Side effects |
|---|---|---|---|---|
| Create | `POST /api/v1/workshop/jobs` (`WorkshopJobAdminService.java:523`) | WORKSHOP_ADMIN | workshop: JobSetupPage (`admin_router.dart:151-163`) | job+assignment+history rows; `JOB_CREATED` audit/notify |
| Assign / unassign / reschedule | `.../assign|unassign|reschedule` (`:729,786ff,854`) | WORKSHOP_ADMIN | workshop: setup/record sheets | assignment rows; technician notification (`JOB_ASSIGNED` :607ff earlier read) |
| Accept / decline | `POST /api/v1/technician/jobs/{id}/accept|decline` (`TechnicianInspectionService.java:501-535`) | TECHNICIAN | technician: assignment invitation | assignmentStatus ACCEPTED/DECLINED; history |
| Item save / sync | `PUT .../items/{itemCode}`, `POST .../sync` (`:243,307`) | TECHNICIAN | technician: assessment screen | assessment rows; conflict records on 409 |
| Signature | `POST .../signature` (`:551`) | TECHNICIAN | technician: signature screen | signature asset + fingerprint hash |
| Vehicle photo | `POST/PUT/complete /technician/jobs/{id}/vehicle-photo` (media module) | TECHNICIAN | technician: vehicle-photo gate | cover photo gates board (Part 2a §2) |
| Complete | `POST .../complete` (`:622-726`) | TECHNICIAN | technician: summary → complete | status→PENDING_REVIEW, score/grade/cap stored, history, workshop notification |
| Approve | `POST /workshop/jobs/{id}/approve` (`WorkshopJobAdminService.java:1146`) | WORKSHOP_ADMIN | workshop: review page | status→APPROVED (`:1212`), report snapshot/documents generation triggered |
| Reject | `.../reject` (`:1226`) | WORKSHOP_ADMIN | workshop: review page | status→REJECTED (`:1270`), reason required |
| Reopen | `.../reopen` (`:1282`) | WORKSHOP_ADMIN | workshop: review/record | REJECTED→IN_PROGRESS (`:1287,1301`) |
| Acknowledge / Close | `.../acknowledge` (`:1313`), `.../close` (`:1343`) | WORKSHOP_ADMIN | workshop: record | acknowledge only from APPROVED (`:1318`); target status after acknowledge **UNCLEAR** (X-G4) |
| Publish / unpublish / revoke / rotate | `.../publish|unpublish|revoke|rotate-token` (`:1403-1584`) | WORKSHOP_ADMIN | workshop: publish page | public link token (hashed), QR PNG, PDF documents |
| Cancel | `.../cancel` (`:943`) | WORKSHOP_ADMIN | workshop: record/setup | status→CANCELLED (`:974`) |

## 2. Authz matrix

### Server: role × endpoint group (today, verified)

| Endpoint group | TECHNICIAN | WORKSHOP_ADMIN | PLATFORM_ADMIN | Public |
|---|---|---|---|---|
| `/api/v1/auth/**` | login/refresh public; me/logout/change `isAuthenticated` (`AuthController.java:70-96`); 2FA enrol/verify `WORKSHOP_ADMIN\|PLATFORM_ADMIN` (`:48,55,63`) — **dormant per NO-2FA decision** | same | same | login, refresh |
| `/api/v1/technician/**` (SUPERSEDED BY technician-job-creation.md — gains POST create) | ✓ class-level (`TechnicianInspectionController.java:44`) | ✗ | ✗ (URL matcher) | ✗ |
| `/api/v1/workshop/**` (jobs, staff, templates, master-read, reports, deliveries) | ✗ | ✓ (`WorkshopJobAdminController.java:52`, `StaffController.java:38`, `WorkshopTemplateController.java:23`, `WorkshopReportController.java:25`, `WorkshopDeliveryController.java:22`) | ✗ | ✗ |
| `/api/v1/platform/**` (hierarchy, workshops, master, templates-config, languages, governance, documents, seed, deliveries-list) | ✗ | ✗ | ✓ every controller class-level (Part 2d matrix) | ✗ |
| `/api/v1/reference/**` reads | ✓ authenticated (`ReferenceController.java:39`) | ✓ | ✓ | ✗ |
| `/api/v1/reference/**` writes | ✗ | ✗ | ✓ per-method (`:112-206`) | ✗ |
| `/api/v1/i18n/ui-messages/**`, `/i18n/languages` | ✓ public bundles (`UiMessageController.java:26-62`) | ✓ | ✓ | ✓ |
| `/r/{token}` public report | — | — | — | ✓ token-gated GET |
| `/api/v1/delivery/webhooks/**` | — | — | — | ✓ HMAC-signed POST |

### Client: role × screen (today, verified Part 1)

| Screen area | Technician app | Workshop app | Platform app |
|---|---|---|---|
| Sign-in | technician only (guard `:48`) | workshopAdmin only (`:63`) | **any session** (`:262-266`) |
| Jobs/execution | technician ✓ | workshopAdmin ✓ | — (no screens) |
| Staff/templates/settings | profile only | workshopAdmin ✓ (unfiltered shell) | platform screens render for any session; data 403s server-side |
| Master library/governance/audit | — | — (api surface exists, UI reachability UNCLEAR) | renders for any session |

### Future (PLANNED — M1/M2, from ADR-1 v2 + hierarchy decision)

| Endpoint group | TECHNICIAN | WORKSHOP_ADMIN | AREA_MANAGER | ORG_ADMIN | ORG_OWNER | PLATFORM_OWNER | PLATFORM_BILLING | PLATFORM_SUPPORT_RO |
|---|---|---|---|---|---|---|---|---|
| technician/** (own branch) | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| workshop/** (active branch) | ✗ | ✓ | ✓ assigned branches | ✓ any branch in org | ✓ | ✗ | ✗ | ✗ |
| org/** (dashboard, users, templates, branding view) | ✗ | ✗ | read/edit assigned | ✓ | ✓ | ✗ | ✗ | ✗ |
| org billing/plan/usage **view** | ✗ | ✗ | ✗ | ✓ view | ✓ view | ✓ | ✓ | ✓ read |
| org billing/plan **write**, suspend org | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ | ✗ |
| platform/** master & governance | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | read-only GET |
| platform/** all GET (support read) | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ |

Client-side mirror (PLANNED): domain v2 roles; guards check *active scope*
(PLATFORM/ORG/WORKSHOP), not global max role; platform app gains the missing
`platformAdmin` guard (P-G1); workshop app admits the four branch-capable
roles with branch predicates (W-G2).

## 3. Data-flow map: client → API → store → DB → files

```
AUTH        all apps ─POST /auth/login|refresh─► identity/AuthService (tx)
            └─► users, refresh_tokens, workshop_memberships (JPA) ─► JWT (uid,role,wid,sid)
            restore: GET /auth/me ─► MeResponse(user, ACTIVE memberships)

JOBS        workshop app ─POST/PUT /workshop/jobs/**─► WorkshopJobAdminService (38tx)
            └─► PlatformJobStore (JDBC) ─► platform_jobs, _assignments, _status_history,
                _results, _approvals, platform_notifications, audit (FieldAuditService)
            technician app ─► TechnicianInspectionService (20tx) ─► TechnicianStore (JDBC)
            └─► platform_job_checklists, platform_assessments(+issue_values,measurements),
                platform_evidence_assets(+derivatives), platform_job_signatures,
                platform_sync_conflicts, platform_job_submissions, platform_job_review_comments
            legacy parallel: WorkshopJobService ─► inspection_jobs, job_assignments (JPA)

EVIDENCE    technician capture ─upload queue─► init→PUT content→complete
            └─► media/VehiclePhotoService + inspections evidence ─► ObjectStorage
                keys: vehicle-photo/{jobId}/{photoId} (VehiclePhotoService.java:88),
                platform-evidence/{jobId}/{assetId}-public.jpg (CleanEvidencePublicationService)
            └─► platform_job_media / evidence tables + evidence_blobs (device Drift, offline)

REPORTS     approve ─► PlatformJobDocumentService + ReportService(hybrid)
            └─► Chromium headless print of Thymeleaf (templates/report/*.html)
            └─► ObjectStorage PDF keys ─► platform_report_versions/_documents,
                platform_public_links (token_hash)  [legacy: reports, report_versions,
                report_artifacts, public_share_links — Task 3 row 7]
            public ─GET /r/{token}─► PublicReportService (legacy-first) /
                CleanPublicReportReader ─► HTML page or PDF bytes

DELIVERY    workshop app ─POST /workshop/jobs/{id}/deliveries─► DeliveryService (JPA)
            └─► delivery_requests/_attempts ─► Scheduler(2s) ─► SMTP/Fake provider
                (+PDF via PlatformReportPdfRenderer) ─► provider webhook ─►
                delivery_webhook_events (dedupe by provider+eventId)

MASTER/     platform app ─► MasterContentService (hybrid) / PlatformItemService /
TEMPLATES   PlatformOptionSetService / PlatformTemplateService
            └─► platform_categories/items/versions, platform_templates/versions/items,
                platform_option_sets/values, platform_evidence_rules, platform_issue_fields,
                platform_measurement_bands, platform_score_bands, platform_grade_boundaries
                [legacy reads/writes still live for reasons/equipment/dropdowns/localized_content]

I18N        platform translation desk ─► content_translation tables ─►
            ContentTranslationWorker (15s) ─► LibreTranslate ─► ui_messages JSON catalogs
            └─► GET /i18n/ui-messages/{client}/bundle ─► app SharedPreferences cache
            reference taxonomy ─► /reference/* ─► client reference_data (ETag cache)
```

## 4. Hardcoded values inventory

| Kind | Values (verified) | Locations |
|---|---|---|
| Brand wordmark | `TrueReport` literals at 12+ lib sites (verification pass list): `signin_mark.dart:14`, `signin_copy.dart:20`, `pit_brand.dart:37`, design_system `technician_shell.dart:43`, `shell_identity_strip.dart:63`, platform `platform_identity_strip.dart:136,583`, `pt_shell.dart:300,979`, `platform_shell_sheets.dart:448`, workshop `ws_shell.dart:274,563` + static web titles `apps/*/web/index.html:32` | see verification-pass.md |
| Brand colours | accent `#006C49` duplicated: generated tokens + `PtPalette`/`WsPalette`/`PitTokens` (Part 1 §1.5); emerald `#10B981` (`tokens.g.dart:53-61`, earlier audit) | 4 places, no runtime override |
| URLs | dev default `http://localhost:8080` (`app_env.dart:27`); localhost checks (`:45-46`); doc example `https://api.example.com` (`:84`); single global `PUBLIC_BASE_URL` for all tenants/links (config, verified earlier); public report paths `/r/{token}` + `/report/{token}` alias | apps + server config |
| Roles | Client enum 3 values (`role.dart:1-4`); server `WorkshopRole{WORKSHOP_ADMIN,TECHNICIAN}` + `platform_admin` boolean (`User.java:40-41`); URL matchers `SecurityConfig.java:98-100`; role strings duplicated in `reference/ReferenceEnums.java` (earlier audit) | client+server |
| Job statuses | `DRAFT, SCHEDULED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, APPROVED, REJECTED, CANCELLED, CLOSED, COMPLETED(?), PUBLISHED(overlay)` — string literals, no shared enum (server grep this pass; client `queue_model.dart:98-128`) | both sides, duplicated |
| Other statuses | Template/item: `DRAFT, PUBLISHED, APPROVED, RETIRED` (grep this pass); report generation `READY/FAILED/GENERATING`; link `PENDING/ACTIVE`; delivery `QUEUED/FAILED` (partial grep — full sets NOT VERIFIABLE this pass) | server stores + client models |
| Limits | JWT access PT15M / refresh P30D / challenge PT5M (`application.yml:91-93`); lockout 5 fails → 15 min (`User.java:152-153`); public-report rate `LIMIT=240` (`PublicReportRateLimitFilter.java:23`, window **UNCLEAR**); delivery 10/hour (`application.yml:139`); **prod multipart 10MB file / 12MB request (`application-prod.yml:9-10`) vs client evidence caps 20MB photo / 15MB video (`evidence_validation.dart:69-73`) — MISMATCH, see X-G1**; client photo 640×480 min, video 5–11s | mixed |
| Timezones | Default `Asia/Dubai` (`Workshop.java:31`); naive timestamps interpreted as Dubai wall time (`shared/time/InstantTimes.java:18`); storage UTC | server |
| Names/keys | DB name `truereport`, storage volume/dir names, JWT issuer/audience config keys (`application.yml`, discovery pass), sender default `reports@truereport.local` (`application.yml:135`, earlier verified), secure-storage key `truereport.session` (`session_store.dart:17`), Drift DB name `truereport_offline` (`offline_database.dart:9`) | everywhere |

## 5. ORG IMPACT table

Every logic item from §§1–4 (and Parts 2a–2d) × the four org features. **B**=billing/subscription limits, **W**=white-label, **R**=6 roles, **O**=Organisation level.

| Logic item | O (org level) | R (6 roles) | B (limits) | W (white-label) |
|---|---|---|---|---|
| Login/session/JWT | JWT gains `oid`+`scope`; select-org step | Role resolution per active scope, not primary-membership | Suspended org → token/session rejected (org ACTIVE check joins `CurrentUserService`) | Brand fetch after org selection; sign-in screens branded per org (subdomain) |
| Router guards (all apps) | needs-selection redirects | Guards keyed on scope+role predicate (fixes W-G2/P-G1) | Suspended/over-limit → dedicated blocked screens | Subdomain resolves org before first paint (web) |
| Shells/menus | Org section(s) in workshop shell; orgs destination in platform | Filtered destinations, id-based selection (W-G4/P-G4) | Billing item visible owner/admin only | Shell identity strip shows org brand (replaces hardcoded wordmarks) |
| Providers/cache | Tenant-keyed providers (W-G5) | Menu/route visibility from same predicate | Usage providers for meters | Brand provider feeds theme |
| Technician offline DB | org_id column; switch≠wipe (Part 2 §5B) | Techs remain branch-scoped | Sync of over-limit branch ops: server rejects job create, not sync of existing work (rule needed in M3) | No effect (device UI unbranded per decision) |
| Jobs queries | Org dashboard aggregates across branches (new read models) | AREA_MANAGER filtered to assigned branches server-side | Job-create checks org job meter at service layer | Report/job PDFs branded by org (branch inherits) |
| Templates | New ORG scope between PLATFORM and WORKSHOP | Org templates editable by OWNER/ADMIN only | Template count not metered (decided: seats+jobs hard, rest soft) | Template-built reports inherit org brand |
| Master content (platform) | Unchanged (global) | Unchanged (platform-only) | Unchanged | Unchanged |
| Reports/public links | Links resolve under org subdomain; tokens unchanged | Public stays public; admin views branch-scoped | Suspended org → public links? **decision needed in M3** (recommend: remain readable, new publishing blocked) | PDF/public pages fully org-branded (templates parameterised) |
| Delivery | Org-level sender identity | Send = workshop/org admins of owning branch | Deliveries soft-metered; 10/h cap becomes per-org keying question | From-name/address per org |
| i18n | Org default language (org.timezone sibling fix) | — | Over-limit/suspended copy keys per client catalog | Brand names are data, not i18n keys |
| Audit | org_id on events; single writer (B-G9) | Support read-only sees org audit (filtered) | Billing events (plan change, suspend) audited | Brand-change events audited |
| Notifications | Org-level notifications (plan/suspend) to OWNER/ADMIN | Branch notifications unchanged | Dunning notices at grace thresholds | Notification emails branded |
| Files/storage | Keys gain `orgs/{oid}/` prefix (M1 §1.3) | — | Storage bytes = org meter (sum of keys) | Logo assets in org prefix |
| URLs/deep links | `{slug}.domain` host → org resolution (web) | Deep links check active scope, not just session | Suspended org subdomain → blocked page | Favicon/title per org on web |
| Settings/profile | Org settings (brand, defaults) vs branch settings split | Owner-only sections gated | Plan/usage section (view-only for customers) | Brand editing = OWNER/ADMIN |

## LOGIC GAPS (cross-cutting, new in 2e)

| # | Gap | Evidence | Proposed resolution |
|---|---|---|---|
| X-G1 | **Prod multipart 10MB (`application-prod.yml:9`) < client video cap 15MB / photo 20MB** — large evidence uploads will 413 in prod while client allows them | `application-prod.yml:9-10` vs `evidence_validation.dart:69-73` (comment claims server accepts 50MB — stale) | M1: align limits (raise prod multipart ≥ client caps or lower client caps); single constants source |
| X-G2 | `COMPLETED` in client terminal bucket but server complete → `PENDING_REVIEW`; canonical terminal vocabulary unclear | `queue_model.dart:98-105` vs `TechnicianInspectionService.java:720-723` | M2: freeze status vocabulary document; map legacy values |
| X-G3 | Decline target job status unclear from reads (assignment DECLINED; job status after decline not verified) | `TechnicianInspectionService.java:518,535` | M2 hygiene: read decline branch fully; document |
| X-G4 | Acknowledge target status unknown (method `:1313` not fully read) | `WorkshopJobAdminService.java:1313,1318` | M2 hygiene read |
| X-G5 | Public-link suspension semantics undecided (org suspend vs live customer links) | §5 table | Founder decision in M3 (recommendation recorded there) |

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

§1 lifecycle CREATE row and §2 authz matrix are **INCOMPLETE**: add technician
path `POST /technician/jobs` (TECHNICIAN, self-assigned ACCEPTED, offline-first
via Drift `job_create` op) converging at ASSIGNED→IN_PROGRESS→…→PENDING_REVIEW.
§5 ORG IMPACT "Jobs queries" row gains: meter check at shared creation service;
suspended-org blocks technician creates identically (decision #9). X-G5 above
is resolved by decision #9. Full design: `technician-job-creation.md`.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
