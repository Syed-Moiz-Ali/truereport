Status: DRAFT, last updated 2026-12-10

# MODULE M2 — Permissions + Platform Sub-Roles + Platform Console + Hybrid Splits + Audit Unification + Status Vocabulary + Legacy Retirement Evidence (+ JC-07)

Preconditions: M1 merged (org model, JWT v2, CurrentUser v2, JC-01..JC-06,
M1-08 upload limits). NO-2FA decision applies. **M2 must NOT do billing
logic** — no plan tables, no meter enforcement, no invoicing (all M3);
M2 only *prepares* the seams (platform BILLING matcher, audit org columns).

## A. Current state (verified)

- Platform authority = one boolean `users.platform_admin`
  (`identity/User.java:40-41`); JWT role string `PLATFORM_ADMIN` synthesised at
  login (`identity/AuthService.java:366-367`); `CurrentUser.isPlatformAdmin()`
  string compare (`shared/security/CurrentUser.java:7-8`); wid must be null
  (`CurrentUserService.java:56-57`, re-verified M1 pass).
- Enforcement layers: URL matchers `/api/v1/platform/**`→PLATFORM_ADMIN,
  `/workshop/**`→WORKSHOP_ADMIN, `/technician/**`→TECHNICIAN
  (`shared/security/SecurityConfig.java:98-100`); per-controller
  `@PreAuthorize(hasRole(...))` everywhere (Part 2d matrix); service-level
  `isPlatformAdmin()` branches in 10 files (grep-verified this pass) incl.
  last-admin guard (`identity/HierarchyService.java:259`).
- `requireWorkshop(caller)` call sites: **40 in 2 files**
  (`jobs/WorkshopJobAdminService.java`, `technician/TechnicianInspectionService.java`) —
  the exact-match WORKSHOP_ADMIN check inside (`WorkshopJobAdminService.java:1673-1678`)
  is the main blocker for ORG_OWNER/ORG_ADMIN/AREA_MANAGER job operations.
- Audit dual pipeline: legacy `audit/AuditService` writes `audit_events`
  (8 caller files: AuthService, HierarchyService, StaffService,
  RefreshTokenRevoker, DeliveryService, DeliveryWebhookService, ReportService,
  WorkshopTemplateService); `shared/audit/FieldAuditService` writes
  `platform_audit_events` (`INSERT` at `FieldAuditService.java:37`, schema
  `V100__platform_admin_clean_baseline.sql:333-347` — no org/workshop columns);
  reads merge both (`identity/PlatformAuditService.java:110,131`).
- Hybrid services (from Task 3 / verification): `reports/ReportService.java`
  (legacy-first `adminForJob:129-141`, clean-first elsewhere `:215,263,291,382`),
  `reports/PublicReportService.java` (legacy-first `:88-104`, clean fallback `:127-135`),
  `masterdata/MasterContentService.java` (fields `:68-82`: clean `PlatformContentStore`
  for categories/items/versions/guide-images; legacy JPA repos for reasons/equipment/
  dropdowns/localized; legacy `ItemConfigRepository` at `:76`).
- Status vocabularies are string literals duplicated client/server (2e §4);
  `COMPLETED` client bucket vs server `PENDING_REVIEW` (X-G2); decline target
  resolved (`TechnicianInspectionService.java:519-528`), acknowledge resolved
  (`WorkshopJobAdminService.java:1313-1339`).
- Legacy jobs path live: `jobs/api/WorkshopJobController.java:23-48` →
  `jobs/WorkshopJobService.java` (JPA `InspectionJobRepository`/`JobAssignmentRepository`).
- Client: platform nav static const 5 (`platform_nav.dart:56-87`), no role guard (P-G1
  fixed in M1-01, assumed present); workshop `AdminApi` mixes platform surfaces
  (`admin_api.dart:8-311`).

## B. Gap list

| Kind | Items |
|---|---|
| Missing | platform_role column; permission catalogue; org columns on audit; clean tables for reasons/equipment/dropdowns; legacy-traffic evidence |
| Partial | Platform matchers (flat `/platform/**`); audit read-merge; hybrid dispatch (inconsistent order per method) |
| Needs refactor | 40 `requireWorkshop` sites → scope-aware branch checks; 10 `isPlatformAdmin` files → permission checks; taxonomy-vs-service transition duplication (B-G10) |
| Keep as is | Stateless JWT + per-request DB revalidation; neutral-404 probing; last-admin guard semantics (re-pointed to OWNER count) |

## C. Target design

1. **Platform sub-roles (D1 default b):** `users.platform_role` ∈
   {OWNER, BILLING, SUPPORT_RO} nullable; `platform_admin` boolean becomes
   derived (`platform_role IS NOT NULL`) during transition, dropped in M6.
   JWT `role` claim becomes `PLATFORM_OWNER|PLATFORM_BILLING|PLATFORM_SUPPORT_RO`;
   `CurrentUser.isPlatformAdmin()` kept as compat shim (= any PLATFORM_* role).
2. **Matchers split before any billing endpoint exists:** `/api/v1/platform/billing/**`
   → OWNER+BILLING (M3 will add endpoints under it); support read-only =
   `GET /api/v1/platform/**` for SUPPORT_RO with all non-GET denied at matcher.
   Order matters: specific billing matcher **before** generic platform matcher
   (`SecurityConfig.java:98` position).
3. **Permission catalogue in code** (no DB permission tables — justified: roles are
   few, change = release; DB tables would need admin UI nobody asked for):
   `PlatformPermission` enum (ORG_MANAGE, MASTER_WRITE, GOVERNANCE_WRITE,
   TRANSLATION_WRITE, REFERENCE_WRITE, AUDIT_READ, BILLING_WRITE, SUPPORT_READ)
   + `OrgPermission` enum (BRANCH_OPERATE, ORG_USERS, ORG_TEMPLATES, ORG_REPORTS,
   BILLING_VIEW). Services call `requirePermission(...)`; `@PreAuthorize` remains
   coarse role gate (defence in depth), services enforce fine grain.
4. **Audit unification:** single writer = `FieldAuditService` →
   `platform_audit_events` (+ new `organisation_id`, `workshop_id` columns);
   legacy `AuditService` delegates to it during transition, then is deleted;
   reads switch to platform table only; `audit_events` frozen archive (drop in M6).
5. **Hybrid splits:** ReportService → clean-first everywhere, legacy branch isolated
   in `LegacyReportService` (frozen, deleted in M2-05 window); PublicReportService
   clean-first; MasterContentService → reasons/equipment/dropdowns move to new
   `platform_reasons/platform_equipment/platform_dropdowns(+values)` tables
   (V167, backfilled), localized-content writes stay legacy until M4 (documented).
6. **Status vocabulary freeze:** canonical constants server-side
   (`JobStatuses`, `TemplateStatuses`, `ReportStatuses`, `LinkStatuses`,
   `DeliveryStatuses`) + client `domain` mirrors generated by hand-sync test;
   `COMPLETED` removed from client buckets (mapped to PENDING_REVIEW);
   publish axis documented as separate `publication_status` (Q53 resolved in card).
7. **Legacy retirement evidence:** legacy endpoints get meter counters
   (`legacy.endpoint{path}`) in M2-05; retirement requires ≥14 days zero calls
   in any environment log + no client callers (already none in repo, Task 3 row 4)
   → controller returns 410 for one release → deleted next release. Tables dropped M6.

## D. Data model (Flyway V167+, renumber by merge order; M1 used up to V166)

| Version | Change | Spec |
|---|---|---|
| V167 | `users.platform_role` | `VARCHAR(32) NULL CHECK IN ('OWNER','BILLING','SUPPORT_RO')`; backfill: `platform_admin=true → 'OWNER'` (seed/no-prod: founder account); keep boolean synced by service until M6 |
| V168 | `platform_audit_events` org columns | Add `organisation_id VARCHAR(36) NULL` (clean-schema type), `workshop_id VARCHAR(36) NULL`, index `(organisation_id, occurred_at)` |
| V167 | Master-data clean tables | `platform_reasons(id,code,name_key?,sort_order...)`, `platform_equipment(...)`, `platform_dropdowns`, `platform_dropdown_values` mirroring legacy columns (exact columns read from entities at implementation); backfill copy; legacy tables frozen read-only after cutover |
| — | No billing tables | Explicitly M3 (V17x+) |

## E. Backend design

- `shared/security/PlatformPermission.java` (new enum) + `CurrentUser.requirePlatformPermission(...)`;
  `OrgPermission.java` similarly. Role→permission mapping constants per role (table in §J).
- `SecurityConfig`: insert billing/support matchers before :98 generic;
  platform matcher becomes `hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')`;
  GET-only support matcher placed before it for non-GET denial.
- `AuthService.resolveRole` (M1 v2 scope logic retained): platform branch emits
  `PLATFORM_<platform_role>`; `CurrentUserService` platform check accepts the three
  strings, still requires wid/oid null.
- `HierarchyService` last-admin guard (`:259`) → count OWNERs (`platform_role='OWNER'` ACTIVE);
  transfer/disable paths updated.
- Audit: `FieldAuditService.record(...)` gains org/workshop params (defaults null);
  8 legacy `AuditService` callers migrated; `AuditService` becomes delegating shim
  (one release), then deleted. `PlatformAuditService` read drops legacy `audit_events`
  query (`:131`) after backfill-verification count check.
- Hybrids: `ReportService` dispatch normalised clean-first (all methods incl.
  `adminForJob :127-141` flip); legacy branch moved verbatim to `LegacyReportService`;
  `PublicReportService.resolve` clean-first (`:88-135` reordered); MasterContentService
  reasons/equipment/dropdowns read/write switch to new platform tables behind same API.
- Status constants: `shared/taxonomy/*Statuses.java`; client mirrors in `domain`.

## F. API contract (changes only)

| Endpoint group | Change |
|---|---|
| `/api/v1/platform/**` writes | OWNER only (BILLING/SUPPORT_RO → 403). Previously any PLATFORM_ADMIN |
| `/api/v1/platform/billing/**` | Matcher reserved; endpoints themselves are M3. OWNER+BILLING |
| `GET /api/v1/platform/**` | + SUPPORT_RO (read-only) |
| Legacy `GET /workshop/legacy/jobs/**` | + meter counter; 410 in retire release (M2-05 step 2) |
| Audit export/query | Unchanged paths; source table switches (response shape unchanged) |

Error compat: new 403s are existing problem shape (`ApiException.forbidden()`).

## G. Business rules (testable)

1. Founder account = OWNER (seeded); last OWNER cannot be disabled/demoted (guard re-pointed).
2. BILLING: org list/detail, org suspend/reactivate (M3 endpoints), usage reads — never master-data/governance/translation writes.
3. SUPPORT_RO: GET anywhere under /platform/**, zero mutations (matcher-enforced, incl. POST webhooks n/a).
4. OWNER: unrestricted platform (today's behaviour).
5. Org permissions: AREA_MANAGER = BRANCH_OPERATE on assigned branches only (M1 rules carry over); ORG_ADMIN ≠ BILLING_VIEW? — decided: ORG_ADMIN gets BILLING_VIEW (read), ORG_OWNER same; AREA_MANAGER no billing (D6 default a).
6. Audit: every platform mutation writes exactly one platform_audit_events row with org/workshop ids when scoped; legacy table receives nothing after cutover.
7. Status freeze: no new status string may ship without adding it to the canonical constants + client mirror + this module's vocabulary table.
8. Legacy endpoints: 410 only after evidence window (zero-call metrics + no client caller) — never silently.

## H. Background jobs / events / schedulers

None new. Legacy report-generation scheduler untouched in M2 (retirement M6).

## I. Client work per app

| App | Changes |
|---|---|
| platform_admin | Guard already M1; role label from JWT role (OWNER/BILLING/SUPPORT); nav predicates hide write actions for BILLING/SUPPORT (master/governance sections read-only or hidden per §J matrix); Organisations screen full version (list→org record→branches, suspend — suspend writes OWNER/BILLING only); `transferUser` added to platform hierarchy client (P-G8); AdminApi surfaces removed from workshop binary happen in workshop app (below) |
| workshop_admin | AdminApi split: platform methods removed from workshop binary interface (W-G6); JC-07: source badge + creator on jobs list/record, admin notification inbox entry for technician-created jobs, reassign unchanged |
| technician | No changes (JC-06 in M1); status bucket fix: remove COMPLETED bucket mapping (X-G2) |

## J. Security and tenancy (authz matrices)

Platform permission matrix (normative for M2):

| Permission | OWNER | BILLING | SUPPORT_RO |
|---|---|---|---|
| ORG_MANAGE (create/suspend orgs) | ✓ | ✓ suspend/reactivate only in M3 endpoints | ✗ |
| MASTER_WRITE (masterdata/templates/reference writes) | ✓ | ✗ | ✗ |
| GOVERNANCE_WRITE (releases) | ✓ | ✗ | ✗ |
| TRANSLATION_WRITE | ✓ | ✗ | ✗ |
| AUDIT_READ | ✓ | ✓ org-scoped | ✓ |
| BILLING_WRITE (M3 endpoints) | ✓ | ✓ | ✗ |
| SUPPORT_READ (all GET) | ✓ | ✓ | ✓ |

Org permissions (from M1 scope rules, unchanged): OWNER/ADMIN = all org
permissions incl. BILLING_VIEW; AREA_MANAGER = BRANCH_OPERATE(assigned)+ORG_REPORTS(assigned).

## K. Observability

Counters: `truereport.platform.denied{permission}`, `legacy.endpoint{path}`
(retirement evidence), `truereport.audit.legacy_writes` (must hit zero before shim removal).

## L. Tests

- Matcher matrix tests (MockMvc): BILLING POST master → 403; SUPPORT_RO POST anything → 403, GET org → 200; OWNER unchanged.
- Last-owner guard: demoting/disabling final OWNER → conflict (mirror of `HierarchyService.java:259` behaviour).
- Hybrid parity: same job via admin report + public link returns identical clean snapshot before/after split (both models present in fixture).
- Audit: mutation → exactly 1 platform_audit_events row w/ org ids; legacy count unchanged post-cutover; export shape unchanged.
- Vocabulary: generated-diff test taxonomy mirror == constants (B-G10); client bucket test (no COMPLETED).
- Legacy: counter increments on legacy endpoint call in test; 410 after retirement flag.

## M. Rollout

Order: M2-01 (roles+matchers, backfill OWNER) → M2-02 (permissions+audit+vocabulary) →
M2-03 (hybrid splits) → M2-04 (console+AdminApi split+JC-07) → M2-05 (legacy evidence window → 410).
Env: none new (platform_role is data). Rollback: role column nullable — revert code keeps
OWNER semantics via boolean sync; audit shim can re-enable dual-write by config revert.

## N. Acceptance criteria

☐ BILLING/SUPPORT_RO tokens behave per §J matrix (tests) ☐ Founder OWNER unrestricted; last-owner guard holds ☐ Audit single-table reads; legacy writes = 0 (counter) ☐ Hybrid parity tests green; clean-first everywhere ☐ Status vocabulary frozen + mirror test green ☐ Legacy jobs endpoint at 410 only post-evidence; workshop binary contains no platform AdminApi methods ☐ JC-07 admin visibility live ☐ No billing logic/tables shipped (M3 boundary held)

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M2-01 | Platform sub-roles + matchers (B-G1/B-G3/B-G13) | OWNER/BILLING/SUPPORT_RO end-to-end auth | `User.java:40-41,106-132`; `SecurityConfig.java:84-101`; `HierarchyService.java:254-259`; 10 isPlatformAdmin files | Flyway V167; shared/security; AuthService role emit | Column+backfill OWNER; JWT role strings; matcher split (billing sub-path first, GET-only support); service branches → requirePlatformPermission; dev-seed OWNER check |
| M2-02 | Permissions + audit unification + vocabulary freeze (B-G9/B-G10/X-G2/X-G3/X-G4) | OrgPermission catalogue; single audit writer; canonical statuses | `FieldAuditService.java:37`; `PlatformAuditService.java:107-131`; `AuditService` callers (8 files); status literal sites | Flyway V168; shared/audit; shared/taxonomy; domain mirrors | Org cols on audit; migrate 8 writers; shim then delete legacy AuditService; status constants + client COMPLETED removal; decline/acknowledge documented |
| M2-03 | Hybrid service splits (B-G4/W-G9) | Clean-first reports/public/master; publish-readiness from server | `ReportService.java:127-141,215-333`; `PublicReportService.java:88-135`; `MasterContentService.java:68-82,397-489` | reports/*, masterdata/*; Flyway V167 | Normalise dispatch order; extract LegacyReportService (frozen); new platform_reasons/equipment/dropdowns tables+backfill; server-side publish actions |
| M2-04 | Platform console completion + AdminApi split (W-G6/P-G8) | Full org screens; transferUser; workshop binary diet | platform workshops feature; `admin_api.dart:8-311` | platform app; workshop AdminApi | Org list/record/branches/suspend UI (writes gated by role); transferUser in platform client; remove platform methods from workshop AdminApi |
| M2-05 | Legacy retirement evidence + 410 (B-G5) | Prove zero legacy traffic/callers, then 410 | Task 3 row 4; `WorkshopJobController.java:23-48` | jobs legacy controller; metrics | Add legacy.endpoint counters; evidence window; flip to 410; tables drop deferred M6 |
| JC-07 | Admin visibility for technician-created jobs | Source badge, creator, admin notification (J-07) | workshop jobs list/record; notifications | workshop app; jobs notify fan-out | Badge+creator from source/created_by; JOB_CREATED_BY_TECHNICIAN to branch admins only |

Dependencies: M1 complete. M2-01 before M2-04 UI gating; M2-03 before M2-05;
M2-02 audit cols before M2-04 console audit views. **Explicitly not in M2:**
plan/subscription/meter logic (M3), branding (M4), SSO/API-keys (M5).

## FIXES APPENDED 2026-12-10 (founder review of M2 draft)

1. **Rule G.5 decided (stray "?" removed):** ORG_OWNER and ORG_ADMIN have
   **BILLING_VIEW (read-only)**; AREA_MANAGER has **none**. §J matrix already
   reflects this — G.5 text above is superseded by this note where it wavers.
2. **V167 pre-task (added to M2-03):** before writing the migration, read the
   legacy entities `MasterReason`, `Equipment`, `MasterDropdown`,
   `MasterDropdownValue`, `LocalizedContent` in full and record exact columns
   (names/types/nullability) in the M2-03 working notes; V167 DDL must mirror them.
3. **Break-glass recovery for last OWNER (new procedure, M2-01):** if the final
   OWNER account is locked out/disabled, recovery is a *manual ops* path, never
   a code backdoor: (a) operator with server/DB access sets
   `users.platform_role='OWNER'` (and syncs `platform_admin=true`) for a named
   founder account via SQL in a maintenance window; (b) founder logs in, creates
   a second OWNER, verifies §J matrix access; (c) incident is recorded in
   `platform_audit_events` by the next OWNER action + a manual audit row inserted
   by the operator SQL with actor = that user, action `OWNER_BREAK_GLASS_RECOVERY`.
   No seed/backdoor accounts in code. Guard from `HierarchyService.java:259`
   (last-owner protection) stays load-bearing; this procedure is the documented escape hatch.
4. **JC-07 notification decision recorded:** JOB_CREATED_BY_TECHNICIAN goes to
   **branch admins of that branch only**; org owner/admin notification is optional
   later (post-MVP). Design file `technician-job-creation.md` §2.5/JC-07 amended by this note.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
