Status: DRAFT, last updated 2026-12-10

# PART 2d — Backend, per module

Founder clarification recorded as design input: **PLATFORM_ADMIN = SaaS owner** (manages organisations, subscriptions, plans, usage, suspension); **customers (ORG_OWNER/ORG_ADMIN) only *view* their plan/usage — never change it.** That maps cleanly onto today's enforcement (all platform writes are owner-only) and is used in §B below.

## Platform authority today (applies to every module)

- **Single boolean:** `users.platform_admin` (`identity/User.java:40-41`, setter `:130-132`). JWT role `PLATFORM_ADMIN` synthesised at login (`identity/AuthService.java:366-367`); `CurrentUser.isPlatformAdmin()` is a string compare (`shared/security/CurrentUser.java:7-8`); platform tokens must have `wid=null` (`CurrentUserService.java:57`).
- **Three enforcement layers:** (1) URL matchers `/api/v1/platform/**`→PLATFORM_ADMIN, `/workshop/**`→WORKSHOP_ADMIN, `/technician/**`→TECHNICIAN (`SecurityConfig.java:98-100`, verified Part 1); (2) per-controller `@PreAuthorize(hasRole(...))` (matrix below); (3) service-level `isPlatformAdmin()` branches in **11 files** — e.g. last-platform-admin guard (`HierarchyService.java:259`), workshop probing guard (`tenancy/WorkshopService.java:29,40`), draft visibility (`reference/ReferenceService.java:363`), delivery (`DeliveryService.java:203`).
- **Supporting multiple platform roles** (owner / billing-only / read-only support) therefore requires, in M2: replace/supplement the boolean with a `platform_role` enum (owner derives `isPlatformAdmin` for compat), split SecurityConfig matchers by sub-path (`/platform/billing/**`, GET-only support), convert the 11 service-level branches to permission checks, and re-point the last-admin guard to count *owners*. Effort L, risk medium — enumerated as B-G1.

## Per-module logic

| Module | Services (tx count) | Schedulers / status machines / validation | Authz (who may call) |
|---|---|---|---|
| **identity** | `AuthService` (11tx), `HierarchyService` (10), `StaffService` (2), `TotpService`, `PlatformAuditService` | Login lockout 5→15m (`User.java:152-153`); TOTP enrol/verify/recovery (controller `:47-62`); password policy 12–128 mixed classes (`PasswordPolicy.java`, verified earlier); refresh rotation+reuse→family revoke (`AuthService.java:154-175`) | `AuthController`: enrol/2fa `hasAnyRole(WORKSHOP_ADMIN,PLATFORM_ADMIN)` (`:48,55,63`), logout/change/me `isAuthenticated()` (`:70-96`); login/refresh public. Hierarchy = PLATFORM_ADMIN class-level (`:35`); Staff = WORKSHOP_ADMIN per-method (`StaffController.java:38-81`) |
| **tenancy** | `WorkshopService` only | Workshop status ACTIVE/DISABLED checked per request (`CurrentUserService.java:66-68`) | Platform list/detail PLATFORM_ADMIN (`PlatformController.java:18`); own-workshop read `isAuthenticated()` with neutral-404 (`WorkshopController.java:28`, service `:29-40`). **Workshop CRUD actually lives in `localization/`** (next rows) — coupling smell, B-G8 |
| **jobs** (SUPERSEDED BY technician-job-creation.md — shared creation core + technician endpoint JC-01/JC-02) | Clean: `WorkshopJobAdminService` (**38tx**, methods `:262-1658` incl. create/patch/assign/consent/cancel/review/approve/reject/reopen/acknowledge/close/publish/unpublish/revoke/rotate/documents/notifications), `PlatformJobDocumentService`, `PlatformJobTokenService`, `PlatformQrService`, `CleanEvidencePublicationService`. Legacy: `WorkshopJobService` (3tx, JPA) | Status machine enforced in-service with conflict codes, e.g. `JOB_NOT_EDITABLE` (`:625,686`), `JOB_NOT_ASSIGNABLE` (`:740,786`), `JOB_NOT_CANCELLABLE` (`:946-953`), `JOB_NOT_PENDING_REVIEW` (`:1157,1230`), `JOB_NOT_REOPENABLE` (`:1287`), `JOB_NOT_APPROVED→publish` (`:1415,1431`); history row per transition (`:974,1212,1270`); optimistic `version` on mutations. No central transition table enforced here (taxonomy exists separately — B-G10) | Both controllers WORKSHOP_ADMIN (`WorkshopJobAdminController.java:52`, legacy `:24`) |
| **technician** | `TechnicianInspectionService` (20tx) over clean JDBC store | Accept/decline (version), item save with baseVersion/clientRevision, sync mutations + conflict recording, signature, complete (client flow Part 2a); evidence init→content→complete with magic-byte inspection (media inspector, earlier audit) | Class-level TECHNICIAN (`TechnicianInspectionController.java:44`, notifications `:16`) |
| **media** | `VehiclePhotoService` | Vehicle-photo gate lifecycle init/upload/complete/delete (client Part 2a §2) | TECHNICIAN (`VehiclePhotoController.java:31`) |
| **templates** | `WorkshopTemplateService` (14tx, JDBC `platform_*`, depends on `MasterContentService` `:50`), `PlatformTemplateService` (12tx) | Template/version lifecycle: draft→publish/approve/reject/retire (client builder Part 2a/2c mirrors); scope rule `PLATFORM ∨ WORKSHOP(same wid)` in queries (earlier verified `WorkshopTemplateService.java:82-85` — not re-read this pass, **UNCLEAR** line) | Platform templates PLATFORM_ADMIN (`PlatformTemplateController.java:28`); workshop templates+master WORKSHOP_ADMIN (`WorkshopTemplateController.java:23`, `WorkshopMasterController.java:18`) |
| **masterdata** | `MasterContentService` (33tx, **hybrid** Task-3 row 9), `PlatformItemService` (8), `PlatformOptionSetService` (10) | Categories/items/versions via clean store; reasons/equipment/dropdowns/localized via legacy JPA repos in same service | All PLATFORM_ADMIN (`MasterContentController.java:27`, config `:34`, option-sets `:27`) |
| **reports** | `ReportService` (7tx, **hybrid dispatch**), `PublicReportService` (7tx, legacy-first→clean), `ReportGenerationService` (1tx, legacy), `ReportPdfService` (Chromium), `ReportTokenService` | Generation scheduler fixed-delay 2s (`ReportGenerationScheduler.java:17`); public token hashed at rest; rate-limit filter trusts XFF (`PublicReportRateLimitFilter.java:58,62` — Step 2) | Admin report WORKSHOP_ADMIN (`WorkshopReportController.java:25`); public `/r/**` permitAll GET (SecurityConfig, verified earlier) |
| **delivery** | `DeliveryService` (6tx, JPA `delivery_requests`), `DeliveryWebhookService` (1tx, HMAC verify) | Scheduler 2s (`DeliveryScheduler.java:19`); per-user 10/h throttle (`DeliveryService.java:161-162`); providers: SMTP real + Fake only (Task 3) — SMS/WhatsApp channels declared, no provider beans | Workshop deliveries WORKSHOP_ADMIN (`WorkshopDeliveryController.java:22`, channels `:17`); platform deliveries PLATFORM_ADMIN (`PlatformDeliveryController.java:15`); webhooks permitAll + HMAC (SecurityConfig `:90` area, earlier) |
| **localization** | 8 services incl. `PlatformWorkshopService` (workshop CRUD!), `PlatformDashboardService`, `PlatformOverviewService`, translation/backlog/readiness | Content-translation worker (shared) 15s (`ContentTranslationWorker.java:96`); language lifecycle wired to LibreTranslate models (compose comment, earlier) | Platform controllers PLATFORM_ADMIN (`PlatformWorkshopController.java:26`, languages `:45`, translations `:34`, dashboard `:13`, overview `:12`, glossary `:21`); `I18nController` me = authenticated, languages permitAll (`:31-43`) |
| **uimessages** | `UiMessageService` | Manifest/bundle serving from JSON catalogs + DB translations | permitAll per-method (`UiMessageController.java:26-62`) — bundles are public by design (no secrets in them; client ships no English, Part 2a §7) |
| **reference** | `ReferenceService` | Taxonomy: statuses/enums/transitions/dropdowns; publish/retire/reorder per-method | Reads `isAuthenticated()` (`ReferenceController.java:39`); **every write** `@PreAuthorize(PLATFORM_ADMIN)` (`:112-206`, constant form); draft visibility platform-only in service (`ReferenceService.java:363`) |
| **documents** | `DocumentTypeService` | Document-type registry feeding report generation | PLATFORM_ADMIN class (`PlatformDocumentTypeController.java:24`) |
| **governance** | `GovernanceService` | Config-health + releases lifecycle submit→approve→publish→deprecate (controller, earlier audit) | PLATFORM_ADMIN class (`PlatformGovernanceController.java:23`) |
| **seed** | (seeder classes, no `*Service`) | Default-checklist seeding; dev seeding blocked in prod by guard (M0) | PLATFORM_ADMIN (`PlatformSeedController.java:11`) |
| **audit** | `AuditService` (legacy `audit_events`) + `shared/audit/FieldAuditService` (`platform_audit_events`) + `identity/PlatformAuditService` (merge-on-read) | Dual writers live (Task 3 row 2: legacy AuditService still called from 8 files) | Reads via platform hierarchy/audit endpoints PLATFORM_ADMIN |
| **shared** | Security (JWT, CurrentUserService DB revalidation), storage (FS prod-forced/S3 code), `PiiCrypto`/`SecretCipher`, `IdempotencyService`, `RetentionService` (cron `:50`, off by default), errors (`ApiException` factories `:48-73`: notFound/forbidden/unauthorized/conflict/unprocessable/validation/versionConflict), `ProductionSafetyGuard` | Outbox: `platform_outbox_events` exists (earlier audit) — current writers **NOT VERIFIABLE** this pass | URL matchers (above) + method security; CSRF disabled, stateless (verified earlier `SecurityConfig.java:78-80`) |

**Cross-module coupling (verified examples):** templates→masterdata (`WorkshopTemplateService` depends on `MasterContentService`); reports→jobs (ReportService uses `PlatformJobStore`/`PlatformJobDocumentService`, Task 3); delivery→reports (`DeliveryService` uses `PlatformReportPdfRenderer`, earlier audit); technician→media (`VehiclePhotoStore` injected, Part 2a); identity→tenancy repositories everywhere; localization→tenancy (workshop CRUD living in localization module, B-G8); reports→inspections legacy repos.

**One-workshop-per-token assumptions (systemic):** JWT single `wid` (`JwtService.java:42`); `CurrentUser` record carries exactly one `workshopId` (`CurrentUser.java:5`) and every service signature takes `CurrentUser caller` (e.g. `WorkshopJobAdminService` methods `:262-1658`); role resolution picks primary membership (`AuthService.java:369-374`, fallback `findFirst` on unordered stream `:371`); per-request membership lookup by wid (`CurrentUserService.java:61`). Cross-branch reads are structurally impossible today — M1's `OrgContext` must extend `CurrentUser`, not bypass it.

**Platform-role readiness per module (founder = owner; future billing-only/support):** today every PLATFORM_ADMIN-gated surface is all-or-nothing — a billing-only admin would gain master-data writes, governance releases, and translation approvals (controllers above). The split points are natural: URL sub-paths don't exist yet (`/platform/**` is flat), so M2 must introduce `/platform/billing/**` + method-GET-only support matchers *before* onboarding any non-owner platform user. Service-level `isPlatformAdmin()` branches (11 files) convert to permission checks in the same pass; the seeded owner (founder) remains unrestricted.

## LOGIC GAPS (backend)

| # | Gap | Evidence | Proposed resolution (owner) |
|---|---|---|---|
| B-G1 | Platform authority is one boolean; owner/billing/support roles impossible without touching matchers + 11 service files + guard counts | `User.java:40-41`, `SecurityConfig.java:98-100`, `isPlatformAdmin` callers list | M2: `platform_role` enum (OWNER/BILLING/SUPPORT_RO), permission-based checks, last-owner guard |
| B-G2 | `CurrentUser` single-workshop record blocks org/cross-branch reads structurally | `CurrentUser.java:5`, JWT `wid` `JwtService.java:42` | M1: CurrentUser v2 (oid, active wid, authorised branches resolved server-side per request) |
| B-G3 | Platform URL space flat (`/platform/**`) — no sub-path seam for billing-only/support roles | `SecurityConfig.java:98` | M2: introduce `/platform/billing/**`, `/platform/support/**` matchers before M3 |
| B-G4 | Hybrid services dispatch legacy/clean inconsistently per method | Task 3 rows 7/9/12; `ReportService.java:129-141` vs `:215` | M2: split hybrids (clean-first everywhere), then retire legacy branches |
| B-G5 | Legacy jobs path still wired end-to-end (controller+service+JPA) | `WorkshopJobController.java:23-48`, `WorkshopJobService.java:33-34` | M0-10 freeze → retire after traffic check (no-prod-data assumed, verify Q01) |
| B-G6 | In-process schedulers (5 @Scheduled) with no verified multi-instance locking → duplicate delivery/report/translation work if scaled horizontally | scheduler grep above | M6: DB claim/lease per worker before >1 instance |
| B-G7 | SMS/WhatsApp channels advertised (`DeliveryChannelsController`) with only Fake provider — client offers channels that go nowhere real | Task 3 row 13 | M5: real providers or hide channels per tenant plan flags |
| B-G8 | Workshop CRUD lives in `localization` module (`PlatformWorkshopController/Service`) — org creation in M1 must not deepen this | `localization/api/PlatformWorkshopController.java:26` | M1: org+branch creation service in `tenancy`/`identity`; deprecate localization-hosted workshop write path |
| B-G9 | Dual audit pipelines merged on read; two writer styles (legacy `AuditService` in 8 files vs `FieldAuditService`) | Task 3 row 2 | M2: single audit writer; org/billing events into it from day one |
| B-G10 | Job status transitions enforced ad-hoc in service (`JOB_NOT_*` scattered) while reference taxonomy also defines transitions — two sources of truth | `WorkshopJobAdminService.java:625-1431` samples; `ReferenceController` transitions | M2: service checks remain enforcement; taxonomy becomes display-only mirror generated from service, or vice versa — pick one in M2 spec |
| B-G11 | No org/plan/usage/brand tables or endpoints (scoped grep empty) | Step 1(b) | M1/M3/M4 as planned |
| B-G12 | Primary-membership fallback is unordered `findFirst` — token branch can differ run-to-run for users without primary flag | `AuthService.java:369-371` | M1: deterministic resolution (explicit active-workshop selection, JWT v2) |
| B-G13 | Dev seeding checks `isPlatformAdmin` (`dev/DevDataInitializer.java:70`) — platform-role split must update dev path too | grep above | M2: seed via OWNER role in dev only |

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

Jobs row above is **INCOMPLETE**: creation logic (`WorkshopJobAdminService.java:522-618`)
must be extracted to a shared creation service (workshop from token, template gate
`:1695-1711`, PII via `PlatformJobStore.insertJob:653-686`, reference `:2577-2586`),
plus new `POST /technician/jobs` (self-assigned, ACCEPTED — today
`initializeAssignmentStatus` only knows INVITED/REVOKED, `PlatformJobStore.java:693-698`),
`GET /technician/template-versions/available`, `platform_jobs.source` column, and
meter/suspension checks in the shared path. Checklist snapshot stays lazy
(`TechnicianInspectionService.java:1036`). Design: `technician-job-creation.md` JC-01..JC-03, JC-08.

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI. Server TOTP code (`identity/TotpService`,
enrol/verify/recovery endpoints `AuthController.java:47-62`, `totp_secret_enc`
storage) stays **dormant behind the off-by-default flag**; removal is optional
later cleanup. `ProductionSafetyGuard` must NOT require TOTP (the proposed
guard check + test are dropped). Security of admin accounts rests on: password
policy, lockout (`User.java:152-153`), M0-07 auth rate limiter (XFF fix),
forgot-password tokens, refresh-token rotation. Re-evaluate 2FA for
PLATFORM_ADMIN before enterprise/SSO sales (open-questions Q49; SSO Phase 5).

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
