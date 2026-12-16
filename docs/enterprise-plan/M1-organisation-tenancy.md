Status: DRAFT, last updated 2026-12-10

# MODULE M1 — Organisation/Tenancy + JWT v2 + Offline Schema v2 (+ JC-01..JC-06)

Preconditions (from readiness-and-plan-corrections.md Part 5, in order):
1. M0-01+M0-02 secrets env-only + rotation/purge (re-verify Q01 counts first).
2. M0-09 hermetic CI (Testcontainers, `mvn verify`, all-app Flutter tests,
   Flyway Java-discovery proof Q27, placeholder-secret guard tests E-04).
3. M0-10 legacy freeze markers (zero deletions).
M1 implementation starts only after 1–3 are merged and CI is green.
First cards: M1-01 (platform guard) and M1-02 (domain/session v2) — no org
screens before those land. NO-2FA decision applies throughout (no TOTP work).

## A. Current state (verified)

- One tenant level: `workshops` (V1 `server/src/main/resources/db/migration/V1__core_tenancy_auth.sql:4-51`);
  `users.platform_admin` boolean (`identity/User.java:40-41`); memberships are
  branch-only (`tenancy/WorkshopMembership.java:16-36`, roles WORKSHOP_ADMIN/TECHNICIAN).
- Token: single `wid`+role from **primary** membership, unordered fallback
  (`identity/AuthService.java:365-374`; claims `shared/security/JwtService.java:29-44`);
  per-request DB validation (`shared/security/CurrentUserService.java:36-75`:
  purpose/audience `:38-39`, user ACTIVE `:48`, session active `:50-55`,
  platform⇒wid null `:56-57`, membership ACTIVE+role match `:60-65`, workshop ACTIVE `:66-69`).
  `CurrentUser` = `(userId,email,role,workshopId,sessionId)` single-workshop record
  (`shared/security/CurrentUser.java:5`).
- Login/refresh/`/me` return ACTIVE branch memberships only
  (`AuthService.java:242-250`, `AuthResponse.java:5-13`, `MeResponse.java:5`);
  no org/branding endpoint exists (scoped grep empty, verification pass).
- Client: `Session.role`=max privilege vs `workshopId`=first (`session.dart:18-41`);
  guards exact-match (workshop `admin_router.dart:63`, technician `:48`), platform none
  (`platform_router.dart:262-266`); memberships consumed via `.first` only (Part 1 §1.3).
- Flyway max is **V158** (verified this pass); 12 Java migrations exist under
  `java/db/migration/`; locations SQL-only (`application.yml:42`).
- Technician offline: Drift schema v1, no workshop/user columns, survives sign-out
  (T-G1); replay `ORDER BY created_at ASC` (`offline_store.dart:545`).

## B. Gap list

| Kind | Items |
|---|---|
| Missing | organisations/organisation_memberships tables; oid/scope JWT claims; select-org/branch endpoints; CurrentUser v2; technician-create path (JC-01..06); offline_jobs table |
| Partial | Platform router guard (absent); domain roles (3 only); session JSON (no org fields); reference-store persistence (workshop/platform) |
| Needs refactor | `resolveRole` primary-only logic; `requireWorkshop` call sites (jobs/templates/reports/delivery services); index-based shell selection; per-screen PtShell wrapping |
| Keep as is | Refresh-token rotation+reuse detection (`AuthService.java:154-175`); per-request DB revalidation pattern; neutral-404 probing guard; shared auth package architecture |

## C. Target design

Organisation becomes the tenant/account (billing+branding owner, ADR-1 v2);
workshop remains the data-isolation branch. Identity stays global (one user row).
Authorisation becomes **scope-based**: every token carries exactly one active
scope — PLATFORM (oid/wid null), ORG (oid set, wid null), or WORKSHOP (oid+wid).
Authorised branches are resolved server-side per request from memberships
(never from JWT branch lists). Existing branch endpoints keep working for
single-branch users unchanged (auto-selection). Technician job creation (JC)
lands on the shared creation core in this module. Platform sub-roles
(OWNER/BILLING/SUPPORT_RO) are **not** in M1 (M2/B-G1); `PLATFORM_ADMIN`
string role remains the only platform role here.

## D. Data model (proposed Flyway sequence — renumber at implementation by max+1)

**V159 clash note:** M0 proposes V159 for `password_reset_tokens`. M1 therefore
starts at **V160** if M0 lands first; if M1 lands first, M1 takes V159+ and M0's
reset table renumbers. Confirm `ls db/migration` at implementation start.

| Version | Table/column | Spec |
|---|---|---|
| V160 | `organisations` (new) | `id BINARY(16) PK`, `name VARCHAR(200) NN`, `slug VARCHAR(120) NN UNIQUE`, `status VARCHAR(32) NN DEFAULT 'ACTIVE' CHECK IN ('ACTIVE','DISABLED')`, `timezone VARCHAR(64) NN DEFAULT 'Asia/Dubai'`, `contact_email VARCHAR(320) NULL`, `billing_email VARCHAR(320) NULL`, `created_at/updated_at DATETIME(6) NN`, `version INT NN DEFAULT 0` (mirrors `workshops`, V1:4-14) |
| V161 | `organisation_memberships` (new) | `id BINARY(16) PK`, `organisation_id BINARY(16) NN FK→organisations`, `user_id BINARY(16) NN FK→users`, `org_role VARCHAR(32) NN CHECK IN ('ORG_OWNER','ORG_ADMIN','AREA_MANAGER')`, `status VARCHAR(32) NN DEFAULT 'ACTIVE' CHECK IN ('ACTIVE','DISABLED')`, `is_primary BOOLEAN NN DEFAULT FALSE`, audit cols; `UNIQUE(organisation_id,user_id)`, index `(user_id,status)` |
| V161 | `organisation_membership_branches` (new) | `id BINARY(16) PK`, `organisation_membership_id FK`, `workshop_id BINARY(16) FK→workshops`, `UNIQUE(membership,workshop)` (area-manager assignments) |
| V161 | `refresh_tokens` (expand) | Add `organisation_id BINARY(16) NULL FK`, `workshop_id BINARY(16) NULL FK`, `scope VARCHAR(16) NULL` — stores current selection server-side so refresh re-issues identical scope |
| V162 | `workshops.organisation_id` + `platform_jobs.organisation_id` (expand) | Both `BINARY(16) NULL`, FK→organisations, indexes `(organisation_id)`, `(organisation_id,created_at)` (jobs denorm decision: set at creation from validated workshop org; R-4/Q58) |
| V163 | Backfill (Java migration preferred) | 1 org per workshop: name/timezone/contact from workshop row (DB values, not DTO — timezone update path was broken, M0-05 fixes going forward); slug generated (lowercase, strip diacritics, non-alnum→`-`, suffix `-2…` on collision) + backfill report; primary WORKSHOP_ADMIN membership → `ORG_OWNER` org_membership (other branch admins unchanged; techs get none); DISABLED workshops → DISABLED orgs; platform_admin users excluded; invalid timezone → `Asia/Dubai` + report row. Rollback: drop new tables/columns (expand phase) |
| V164 | Enforce | `workshops.organisation_id NOT NULL`, `platform_jobs.organisation_id NOT NULL`, FKs validated, CHECKs added |
| V165 | JC-01 `platform_jobs.source` | `VARCHAR(16) NULL` → backfill `'ADMIN'` → `NN DEFAULT 'ADMIN' CHECK IN ('ADMIN','TECHNICIAN')` |
| V166 | JC-03/JC-04 toggles | `platform_template_versions.self_service_enabled BOOLEAN NN DEFAULT FALSE`; `workshops.technician_create_jobs BOOLEAN NN DEFAULT TRUE`; `workshop_memberships.can_create_jobs BOOLEAN NULL` (NULL=inherit branch) |

## E. Backend design

- **`CurrentUser` v2** (record adds `organisationId`, `scope`): keep existing
  accessor names where semantics hold (`workshopId()` = active branch, null in
  ORG/PLATFORM scope). New helpers: `requireBranch(workshopId)` (membership or
  org role covering branch), `requireOrg()`, `authorisedBranchIds()` resolved in
  `CurrentUserService.require` per request (DB loads: user ACTIVE → session ACTIVE
  → scope resolution: PLATFORM (flag, wid/oid null) | ORG (org_membership ACTIVE +
  org ACTIVE) | WORKSHOP (branch membership ACTIVE *or* org membership covering
  branch + workshop ACTIVE + workshop.organisation_id == oid)). Old tokens
  (no oid/scope claims) accepted during transition: derive WORKSHOP scope from
  wid + workshop.organisation_id (grace window ends with client rollout, M1-03 test).
- **`JwtService.issueAccess` v2:** claims add `oid` (when set) + `scope`;
  `wid` retained (compat, R-2). Signature gains oid+scope params; challenge unchanged.
- **`AuthService`:** `resolveRole` replaced by scope resolution: login returns
  memberships + `organisations[]` (id,name,slug,role) additively in
  AuthResponse/MeResponse (new DTO fields, old clients ignore); default selection =
  single-org/single-branch auto-select (no extra step for today's users); token
  branch = *selected* branch (primary membership only as initial default).
  Select endpoints (below) update refresh-token row selection + issue fresh access
  in same family. Refresh (`:154-175` pattern) re-reads stored selection.
- **`OrganisationService`** (new, tenancy): atomic create (org+first branch+owner
  user or existing-user membership) in one tx, idempotency-key support (existing
  pattern `WorkshopJobAdminService.java:527`); suspend/reactivate org (status flip,
  cascades via CurrentUserService org ACTIVE check); branch list per org.
- **Creation extraction (JC-01):** `JobCreationService.create(caller, request, actorKind)`
  extracted from `WorkshopJobAdminService.create:522-618` + template gate
  (`:1695-1711`) + store (`PlatformJobStore.java:653-714`); admin path behaviour-identical;
  technician path forces assignee=caller, ACCEPTED init (new store method next to
  `initializeAssignmentStatus:693-698`), consent required=true (founder-confirmed),
  rate limit 20/hour/user (env `JOB_CREATE_RATE_PER_USER_PER_HOUR`, default 20),
  audit `source`. Meter/suspension checks are M3 hooks — M1 leaves extension points.
- **Transactions:** org creation, select (refresh-row update + token issue),
  job creation all single-tx; backfill migration tx per workshop batch.

## F. API contract (new/changed only; everything else unchanged)

| Endpoint | Auth | Request → Response | Errors |
|---|---|---|---|
| `POST /api/v1/auth/select-organisation` | authenticated (any scope) | `{organisationId}` → `AuthResponse`-shaped body (new access token scope=ORG + organisations list) | 404 neutral `ORGANISATION_NOT_FOUND`, 403 `ORG_SUSPENDED` |
| `POST /api/v1/auth/select-workshop` | authenticated | `{workshopId}` (+ optional organisationId must match) → access token scope=WORKSHOP | 404 neutral `WORKSHOP_NOT_FOUND`, 403 `ORG_SUSPENDED` |
| `GET /api/v1/auth/me` (changed, additive) | authenticated | `MeResponse` gains `organisations[]`, `activeOrganisationId`, `activeWorkshopId`, `scope`; `MembershipDto` gains nullable `organisationId`, `organisationName`, `orgRole` | unchanged |
| `POST /api/v1/platform/organisations` | PLATFORM_ADMIN | `{organisation{name,slug?,timezone?,contactEmail?,billingEmail?}, branch{name}, owner{email,displayName,temporaryPassword}}` + `Idempotency-Key` header → 201 org DTO (+branch, +ownerMembershipId) | 422 validation (slug format/collision → suggest suffix), 409 `USER_EMAIL_EXISTS` |
| `GET /api/v1/platform/organisations` / `/{id}` / `/{id}/branches` | PLATFORM_ADMIN | minimal list/detail for M1 (full console = M2) | 404 neutral |
| `POST /api/v1/technician/jobs` | TECHNICIAN (scope WORKSHOP) | JC design §2.2 (assignee forced; consent required) | §2.2 table + 429 `JOB_CREATE_RATE_LIMITED` |
| `GET /api/v1/technician/template-versions/available` | TECHNICIAN | self-service templates w/ item counts + cached detail payload for offline prefetch | 403 `JOB_CREATE_DISABLED` |

Compat: old clients ignore new JSON fields; old tokens (wid-only) accepted via
derived scope; `wid` claim retained in WORKSHOP scope forever (R-2).

## G. Business rules (testable)

1. Platform tokens: oid=null, wid=null, scope=PLATFORM (unchanged semantics).
2. ORG scope token: wid=null; branch endpoints reject it (need select-workshop) except org-scoped GETs (M2+).
3. WORKSHOP scope: oid+wid set; wid's org must equal oid, else token invalid (401 AUTH_SESSION_INACTIVE pattern).
4. AREA_MANAGER: branch access only via organisation_membership_branches rows; unassigned branch → neutral 404.
5. Suspended org (status DISABLED): select endpoints 403; existing WORKSHOP tokens fail per-request org ACTIVE check; public links unaffected (decision #9).
6. Auto-select: exactly-1-org + exactly-1-branch users get WORKSHOP token at login with zero extra calls.
7. Slug: unique, immutable after first public link exists (edit before that allowed via platform API — rule enforced server-side).
8. Backfill: exactly 1 org per pre-existing workshop; primary branch admin → ORG_OWNER; platform admins get no org memberships; DISABLED workshop → DISABLED org.
9. Technician create: assignee=caller, assignmentStatus=ACCEPTED, template must pass published gate + self_service_enabled, consentGranted must be true, ≤20/hour/user (configurable), branch toggle/per-tech override enforced (403 JOB_CREATE_DISABLED).
10. Offline replay order + rejected-but-retained for suspended orgs (JC design §2.4, founder-confirmed).

## H. Background jobs / events / schedulers

No new schedulers in M1. New audit events: `ORG_CREATED`, `ORG_SUSPENDED`,
`ORG_REACTIVATED`, `AUTH_SCOPE_SELECTED` (org+branch ids, never tokens),
`JOB_CREATED` gains `source` field in payload map.

## I. Client work per app

**Shared packages first (M1-01/M1-02):**
- `domain`: Role gains orgOwner/orgAdmin/areaManager; Membership gains org fields
  (nullable, old JSON defaults); Session gains `organisations`, `activeOrganisationId`,
  `activeWorkshopId`, active-scope `role`; `workshopId` getter returns *active* branch
  (fixes W-G3 by construction); `TemplateScope` gains ORG + unknown→least-privilege (E-02).
- `auth`: repository gains select calls; session JSON additive keys (old stored sessions
  parse → auto-select defaults); sign-out unchanged except technician Drift wipe hook (M1-11).
- `api_client`: getters for select endpoints + technician create/templates (JC ids).
- `design_system`: shell identity strip parameterised by org name (text seam; colours M4).
- `l10n`: en keys for select screens/errors (org select, branch select, suspended,
  create-job strings) — ar/es/fr/de via translation desk before M1 UI freeze (T-G5 fallback protects).

| App | Changes |
|---|---|
| workshop_admin | Guard: admit WORKSHOP_ADMIN + ORG_OWNER/ORG_ADMIN/AREA_MANAGER with active branch (pure guard fn extracted like technician's); select screens (org if >1, branch if >1 authorised); switcher in shell identity area (rail+dock); id-based shell selection (W-G4); tenant-keyed providers + switch protocol (M1-06); settings: branch toggle + per-tech override (JC-04 UI); job form unchanged except source badge elsewhere |
| platform_admin | **Guard first (P-G1):** pure `platformRedirect` requiring platformAdmin; shell hoisted to router ShellRoute (P-G3); nav model with predicates (P-G4); Organisations list/record minimal (M2 expands); org create form = atomic endpoint (P-G7); locale init from manifest (P-G5) |
| technician | Guard checks active membership role==technician (T-G2); New Job flow (JC-06: form, picker w/ Drift prefetch, offline/rejected states, consent required toggle); Drift schema v2 (M1-11: org/workshop/user columns + `offline_jobs`, sign-out wipe); reference store already persisted |

**Offline impact:** schema v2 migration in code (Drift `schemaVersion` 1→2,
`onUpgrade` adds columns with defaults + creates `offline_jobs`); existing local
data maps to the signed-in user's branch at upgrade (single-user devices assumed;
multi-user device → wipe-on-upgrade-if-unattributable, documented in card).

## J. Security and tenancy

Authz matrix: cross-cutting-maps.md §2 "Future" table is normative for M1
endpoint groups (PLATFORM_BILLING/SUPPORT_RO columns land in M2).
Isolation rules: (1) branch data endpoints always verify caller covers path
workshop (membership or org role+assignment); (2) org endpoints verify oid from
token == path org; (3) neutral 404 for cross-tenant probes (existing pattern
`WorkshopService.java:29-33`); (4) suspended org blocks select/create/publish paths,
never public reads (decision #9). Audit: §H events + existing JOB_CREATED source field.
PII: unchanged (`PiiCipher` at insert, `PlatformJobStore.java:666-669`); search tokens
already workshop-scoped (`:301-305`) — org search is branch-by-branch fan-out in M2+.
Abuse: JC-02 rate limit 20/hour/user on technician creates; auth limiter is M0-07.

## K. Observability

Counters: `truereport.auth.scope_selected{scope}`, `truereport.jobs.created{source}`,
`truereport.jobs.create_rate_limited`. Logs: backfill report counts (orgs created,
slug collisions, invalid timezones, ownerless workshops) emitted at migration time.

## L. Tests

- **Guard unit (pure fns):** platform guard rejects workshop/tech sessions; workshop guard admits 4 roles w/ active branch, rejects technician/platform; technician guard admits tech+admin user into tech branch (T-G2).
- **Domain unit:** old session JSON (no org fields) parses → auto-select; unknown role string → least privilege (never admin); TemplateScope.fromJson('ORG')≠platform, unknown→workshop.
- **Backend integration (Testcontainers):** login single-branch user → WORKSHOP token unchanged shape (+oid/scope claims); multi-org user → ORG token → select-workshop for assigned/unassigned branch (area mgr 404 on unassigned); suspended org → select 403 + existing token 401, public link still 200 (decision #9); refresh preserves selection; cross-branch template in tech create → 404.
- **Migration test:** V160–V166 apply on empty DB; backfill on seeded two-workshop DB (one DISABLED, duplicate names, no-primary membership) → orgs/slugs/owners per rules §G.8; enforce NOT NULL passes.
- **JC E2E:** tech create online → complete → review; offline create+assess+evidence → reconnect → one server job, order preserved; suspended replay retained then syncs after reactivation; rate limit 21st create/hour → 429.
- **Golden:** select-org/select-branch screens, switcher (rail+dock), New Job form states incl. offline/rejected — per-screen diffs reviewed (R-6).

## M. Rollout

- Order: M1-01 guard+domain → M1-02 JWT/CurrentUser backend (dual-accept old tokens) →
  M1-04 schema expand → backfill report review (founder eyeballs slug/owner list) → enforce →
  M1-05 atomic create → client switcher/screens → JC-01..06 (JC-05 after M1-11 schema) →
  M1-08 upload limits (**before pilot**, can land independently early).
- Config/env (names only): `JOB_CREATE_RATE_PER_USER_PER_HOUR` (default 20),
  `MULTIPART_MAX_FILE_SIZE`/`MULTIPART_MAX_REQUEST_SIZE` values per decision #10,
  plus M0 env set unchanged. No feature flag needed: branch toggle column defaults ON.
- Rollback: expand migrations droppable; enforce rollback = pre-enforce backup restore;
  client: domain v2 parses old session JSON (forward/backward safe); backend dual-accept
  window removed only after pilot devices updated.

## N. Acceptance criteria

☐ Platform app rejects non-platform sessions (test) ☐ Org roles reach workshop shell; technician/platform sessions still rejected there ☐ Multi-org user: select org→branch works, branch switch swaps token + caches with zero stale data (test) ☐ Single-branch user login flow byte-identical UX, token gains oid/scope only ☐ Backfill report reviewed; every workshop has exactly 1 org; slugs unique ☐ Technician creates job online and offline end-to-end; replay order + idempotency proven; suspended-org replay retained (decision #9 test) ☐ Rate limit 20/h enforced (config override test) ☐ Upload limits aligned (decision #10 values live in prod profile; 15MB/20MB uploads pass) ☐ Drift v2 upgrade keeps existing queue; sign-out wipes account data ☐ All suites green in CI (M0-09 harness)

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M1-01 | Platform guard + pure guard extraction | Close P-G1; make guards testable | `platform_router.dart:252-276`; `technician_router.dart:37-52` (pattern); `admin_router.dart:48-90` | platform router; workshop guard fn extraction | Pure redirect fns per app; platform requires platformAdmin; tests first |
| M1-02 | Domain/session v2 | Six roles, org memberships, active triple (W-G2/W-G3/E-02) | `session.dart`, `role.dart`, `membership.dart`, `template_contracts.dart:2-14` | `packages/domain` | Role+apiValues; Membership org fields; Session active oid/wid/role; TemplateScope ORG + unknown→workshop |
| M1-03 | Backend JWT v2 + CurrentUser v2 + select endpoints | oid/scope claims; scope resolution; dual-accept old tokens | `JwtService.java:29-44`; `CurrentUserService.java:36-75`; `AuthService.java:154-175,242-250,344-374` | shared/security, identity, DTOs (+Flyway V161 refresh-token cols) | Claims+selection storage; select-org/branch endpoints; `/me` additive fields; old-token grace |
| M1-04 | Org schema + backfill | organisations/memberships/branches tables; workshop+job org FKs | V1 schema; `Workshop.java`; V105 jobs schema | Flyway V160–V164 | Expand→Java backfill w/ report→enforce; slug rules §G.7-8 |
| M1-05 | Atomic org+branch+owner creation | Replace two-step workshop+admin creation (P-G7/B-G8) | `PlatformWorkshopService.java:50-114`; `HierarchyService.java` create paths; workshop form `:239-251` | tenancy `OrganisationService` + platform endpoint | Single tx; idempotency-key; slug validation; platform minimal screens |
| M1-06 | Tenant-keyed providers + switch protocol | No cross-branch cache leaks (W-G5/R-1/R-2) | workshop providers; shell; router closure state | workshop app providers/shell/router | (oid,wid) family keys; switch = swap token→invalidate→re-home→reset closure state |
| M1-07 | Platform shell hoist + nav model | Router ShellRoute; predicate nav (P-G3/P-G4/W-G4) | `platform_nav.dart`; `pt_shell.dart:120`; workshop shell `:134-135` | platform router/shell; workshop selection id-based | Hoist shell; nav entries w/ predicates; kill dead PlatformShell |
| M1-08 | Upload-limit alignment (decision #10) | Multipart 50/55MB + octet cap 50MB | `application-prod.yml:8-10`; evidence PUT controllers | config + cap filter/interceptor | Values in prod profile; cap error shape; pre-pilot verification script |
| M1-09 | Locale init + i18n fallback | Manifest-driven date locales; en fallback (T-G5/T-G6/P-G5) | `main.dart` ×3; `remote_english.dart:5-6` | l10n package + app mains | Init per manifest; fallback bundle merge; CI completeness check |
| M1-10 | Persist reference taxonomy (workshop/platform) | Parity with technician (W-G8/P-G10) | `providers.dart:19-20`; mains | app overrides | SharedPreferences store override in both apps |
| M1-11 | Drift schema v2 (T-G1) | Org/workshop/user columns everywhere; sign-out wipe | `offline_database.dart:21-114`; `offline_store.dart`; `auth_controller.dart:145-163` | technician offline layer | v2 migration; scoped queries; wipe on account change (not branch switch) |
| JC-01 | Shared creation core + source column | One create path both actors (J-03/J-10) | `WorkshopJobAdminService.java:522-618`; `PlatformJobStore.java:653-714` | jobs extract; Flyway V165 | Behaviour-identical admin refactor first, then source field |
| JC-02 | Technician create endpoint (J-02/J-09) | POST /technician/jobs + ACCEPTED + 20/h limit + consent required | JC-01 output; `TechnicianInspectionController.java` routes | technician controller/service; store ACCEPTED init | Force assignee; template+self-service gate; rate limit env-configurable |
| JC-03 | Self-service template list | GET technician templates + opt-in column (V166) | `WorkshopJobAdminController.java:66-68`; template builder | endpoint + builder checkbox | Branch/platform published + self_service only; detail payload for prefetch |
| JC-04 | Creation toggles | Branch default ON + per-tech override (V166) | membership entity; workshop settings/staff | columns + settings/dossier UI | Enforcement 403 JOB_CREATE_DISABLED both layers |
| JC-05 | Offline jobs replay | offline_jobs table + job_create op (J-05) | §1d files (§2.4 design) | Drift (with M1-11 v2), SyncService | Local create, id mapping, held dependents, rejected-retained |
| JC-06 | Technician New Job screens | Form+picker+states (§2.5) | JobSetupPage; bay home; validation | technician features/jobs/new_* | Consent required toggle; template prefetch to Drift; offline/rejected states; goldens |

Dependencies: M1-01+M1-02 before client screens; M1-03+M1-04 before M1-05/06;
JC-01 before JC-02; JC-03/JC-04 before JC-06; M1-11 before JC-05 (same Drift migration);
M1-08 independent — land any time before pilot. Preconditions 1–3 (Part 5) gate all cards.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
