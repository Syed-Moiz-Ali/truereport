Status: DRAFT, last updated 2026-12-16

# Decisions — fixed inputs for all modules

Business decisions are the founder's. Technical decisions below were made by
the architect from repo evidence. Agents do not relitigate either set; to
change a decision, add a dated superseding entry here first.

## Founder business decisions (2026-12-10)

| # | Decision | Detail / consequence |
|---|---|---|
| 1 | **No prod data today** | No live customer data. Secret rotation simplifies accordingly; legacy-data checks become row-count verifications. **Re-verify row counts at implementation start** — if any real data is found, stop and re-plan affected cards |
| 2 | **UAE, AED + 5% VAT** | Launch market/currency/tax. Matches existing `Asia/Dubai` default (`server/src/main/java/com/truereport/tenancy/Workshop.java:31`). All pricing/invoice specs in AED incl. VAT fields |
| 3 | **Manual invoicing first** | Gateway seam (provider interface + signed idempotent webhook intake) is built in M3; Razorpay/Stripe plugged in later. Manual ledger must be able to become subscription state without schema change |
| 4 | **Own-server Compose hosting** | Existing `deploy/docker-compose.yml` path stays. Filesystem storage stays (prod guard `shared/config/ProductionSafetyGuard.java:37-38` unchanged); S3 enablement deferred post-MVP |
| 5 | **Hybrid meters** | Hard limits: seats = unique active users per organisation + jobs/month. Soft meters: storage bytes, deliveries sent. Server-side enforcement only (ADR-3) |
| 6 | **Mid-market pricing** | Serious per-org pricing (entry tier in the tens-to-low-hundreds AED/month range — concrete tiers are specified in M3, not here) |
| 7 | **Team = 2 devs + part-time QA** | Task cards sized ≈1 dev-day each; parallelism in rollout plans assumes two implementers |
| 8 | **No fixed deadline** | Quality/sequence first; no date-driven scope cuts |

## Earlier fixed decisions (carried in, unchanged)

| Decision | Rule |
|---|---|
| Target customers | **Chains/multi-branch groups AND single workshops.** Single workshop = Organisation with 1 branch; its UX must not change |
| ADR-1 v2 tenant model | **Organisation = SaaS tenant/account. Workshop = branch.** Org owns billing + branding + subscription. Workshop is the data-isolation boundary for jobs/evidence/customer-vehicle data. Platform admin sits above orgs (not a member) |
| ADR-2 schema | `platform_*` (JDBC stores) is the target for **jobs, templates, execution, master items/categories/guide-images**. The legacy-modelled **core stays and is extended**: `users`, `workshops`, `workshop_memberships`, `refresh_tokens`, delivery, audit. Org tables follow the `workshops` pattern (BaseEntity, `BINARY(16)` UUIDs) |
| Legacy deletion gate | Nothing legacy is deleted until ALL THREE hold: (a) hybrids split (`reports/ReportService.java`, `reports/PublicReportService.java`, `masterdata/MasterContentService.java`), (b) prod traffic/data checked per table, (c) live public-link tokens counted. Endpoint-by-endpoint only |
| ADR-3 billing | One subscription per **Organisation** (no franchise level for now). Meters computed server-side from DB state; prices never trusted from client. Trial/grace/suspension at org level via org status |
| ADR-4 white-label | Brand profile owned by **Organisation**, inherited by branches. One app binary, dynamic in-app branding after login. **Subdomain only in v1** (`{org-slug}.…`). Per-branch brand overrides deferred. No per-tenant store builds at MVP |
| Customer/vehicle history | Stays **per-branch** in v1 (no cross-branch customer record merging) |
| Roles (6) | `PLATFORM_ADMIN` (global) > `ORG_OWNER` (org: everything incl. payment ownership/transfer) > `ORG_ADMIN` (org: all branches ops/users/templates/reports, billing view) > `AREA_MANAGER` (assigned branches only, **edit + report**) > `WORKSHOP_ADMIN` (one branch) > `TECHNICIAN` (one branch) |
| JWT v2 | Claims: `uid`, `role`, `scope` ∈ {PLATFORM, ORG, WORKSHOP}, `oid`, `wid`. Branch lists stay server-side (resolved per request — existing pattern `shared/security/CurrentUserService.java:46-70`). Two-level switch: select organisation → select workshop. Technicians land directly in their branch. Every switch audit-logged. Platform admin: `oid=wid=null` |
| SSO | **Not in v1** — fast-follow in M5, configured per Organisation |
| Impersonation | **Skipped at MVP** — no "act as customer" feature until separately designed (audited, time-boxed) |
| Seat rule | Unique active users across the org (same person in 2 branches counts once) |
| Area manager rights | Can operate (edit) inside assigned branches + cross-branch reporting filtered to assigned branches |

## Technical decisions derived from the above (architect-owned)

| # | Decision | Why |
|---|---|---|
| T1 | Shared DB, `workshop_id` isolation + FKs; no DB/schema-per-tenant | Existing model; FK-less `platform_*` tables get FKs in M1 (debt, not pattern to copy) |
| T2 | Modular monolith stays; new modules `billing`, org tenancy extensions beside `tenancy/` | Modulith boundaries exist; no broker/queue infra to justify microservices |
| T3 | In-process DB-polling schedulers stay for v1 | Externalising queues is M6, gated on multi-instance need |
| T4 | Testcontainers MySQL for hermetic backend tests | Migrations/triggers are MySQL-specific; H2 would lie |
| T5 | Additive-only API changes under `/api/v1`; forward-only Flyway (expand→backfill→enforce) | Shipped mobile clients; no down-migration infra exists |
| T6 | Manual-invoicing ledger designed as future subscription state | Avoids rework when the gateway lands in M3/M5 |

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI. Existing server TOTP code stays dormant
(flag off); removal is optional later cleanup.

Compensating controls KEPT: password policy, account lockout, M0-07 auth rate
limiter (with the XFF fix), forgot-password flow.

Superseded by this decision, everywhere in the plan:
- Issues W-G1 and P-G2 (TOTP lockout / missing enrol UI) = **SUPERSEDED (moot)**.
- M0 rule G7 and the M0-08 TOTP scope and the `ADMIN_TOTP_REQUIRED` flip in
  M0-03 / §0.2 = **REMOVED**. `ProductionSafetyGuard` must NOT require TOTP;
  the TOTP guard test is dropped.
- KEPT from those sections: guard tests for placeholder secrets, XFF fix,
  iOS plist card, reconnect-sync tests.
- New open item: "optional later: re-evaluate 2FA for PLATFORM_ADMIN before
  enterprise/SSO sales (SSO in Phase 5 will cover most customers)" — see
  `open-questions.md`.

## DECISIONS RECORDED 2026-12-10 (suspension + upload limits)

| # | Decision | Detail |
|---|---|---|
| 9 | **Suspended organisation: existing public report links stay readable; only new publishing, new jobs and new users are blocked** | Resolves X-G5 / Q54. Enforcement points (M3): block publish endpoint, job-create, user-create/invite for orgs whose subscription is suspended/past-grace; public `/r/{token}` resolution unchanged. Reactivation on payment resumes all three |
| 10 | **Upload limits aligned server-side (must-fix BEFORE any pilot)** | Chosen values: prod multipart `max-file-size: 50MB`, `max-request-size: 55MB` (raised from 10MB/12MB, `application-prod.yml:9-10`); explicit octet-stream evidence cap **50MB** (new config, evidence PUTs are `@RequestBody byte[]`, `TechnicianInspectionController.java:171-177`); client caps **unchanged** (photo 20MB, video 15MB, vehicle photo 8MB, `evidence_validation.dart:50,69,73`). Reverse-proxy/tunnel: the 16MB Microsoft Dev Tunnels limit (`evidence_validation.dart:70`) is dev-only; production (own-server Compose, no shipped proxy) must accept ≥50MB — any TLS proxy added in M1/M6 MUST set body limit ≥50MB (e.g. nginx `client_max_body_size 50m`) as a pre-pilot checklist item. Verify pre-pilot: 15MB video + 20MB photo upload through prod profile succeeds |

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

Founder requirement: technicians can also create a job card and perform it
themselves. Verified today: **no technician create path exists** (server routes
`TechnicianInspectionController.java:56-213`, client api surface, e2e tool uses
workshop route `tools/e2e_create_job.js:34`). Design: `technician-job-creation.md`
(shared creation core, `POST /technician/jobs`, self-assignment ACCEPTED,
offline-first via Drift `job_create` op, source column ADMIN|TECHNICIAN).
Defaults adopted: D-J1 branch toggle ON + per-tech override; D-J2 offline
creation allowed; D-J3 no admin pre-approval (normal review is the gate);
D-J4 offline replay accepted over meter (flagged), suspended-org replay
rejected-but-retained; D-J5 templates opt-in per version (`self_service_enabled`).
Supersedes/incompletes: hierarchy TECHNICIAN row, cross-cutting lifecycle/authz,
logic-spec lifecycle sections (full list in technician-job-creation.md).

## FOUNDER CONFIRMATIONS 2026-12-10 (technician job creation details)

- **Suspended-org offline replay: rejected-but-retained, syncs after
  reactivation — CONFIRMED** (JC-08/M3 must implement exactly this; Q63 closed).
- **Consent: technician records customer consent in the New job form;
  toggle REQUIRED before submit** (server enforces `consentGranted=true` for
  technician creates); workshop admin sees consent on review. (JC-06/JC-02; Q64 closed.)
- **Per-user job-create rate limit added to JC-02: default 20 creates/hour,
  configurable** (env name in M1 spec). (Q65 closed.)
- **Prefetch self-service template details into Drift while online** (JC-06) so
  offline checklist work is possible for cached templates.

## DECISION CHANGE: HISTORY PURGE DEFERRED (appended 2026-12-15)

M0-02 secret **rotation is DONE** (`1956a20d`, 2026-12-13, FIX.1/A-FF-10):
DB password, JWT secret and app encryption key rotated; launchers load the
gitignored `server/.env.local` and fail loudly when absent; previous
encryption/PII keys kept only as a decrypt key ring for legacy rows. All
sessions were invalidated (accepted). The old values are revoked/dead but
remain in git history.

**Exception:** the filter-repo **history purge is deferred** (not done).
**Condition:** purge history before the repo is made public or shared
outside the team. Until then, M0-02 is recorded DONE (rotation) with this
exception in `PROGRESS.md`; the R0–R6 runbook in the M0 spec stands for the
later purge. No other decision changes.

## PROPOSED 2026-12-11 — Localization simplification (awaiting founder approval)

**PROPOSED, not yet decided:** adopt `localization-simplification.md` target:
(A) static UI → bundled Flutter ARB (en/ar/es/fr, English fallback, typed keys,
no backend needed to render UI); (B) dynamic business content stays DB-driven
(worker, glossary, review, publish gates kept; editing moves into item/template
editors as language tabs). Standalone Languages management module removed only
in L5 after all apps migrate. Supersedes M1-09 scope when approved.
Open sub-decisions: Q110 German support, Q111 central review queue retention,
Q112 gen-l10n structure. No code changes until founder approves target.

## DECISION 2026-12-16 — Localization simplification APPROVED; M-track halted

Founder approved the target architecture in `localization-simplification.md`:
(A) static UI as bundled Flutter ARB (en/ar/es/fr, English fallback, typed keys,
no backend needed to render UI); (B) dynamic business-content localization
retained DB-driven (worker, glossary, review, publish gates kept; editing moves
into item/template editors as language tabs). The standalone Languages
management module is removed only in L5, after all apps have migrated (L2).

**Sequencing instruction (founder, 2026-12-16):** complete initiative L0–L6
BEFORE continuing the M-track. M1-03 and M1-04 are on hold; the rest of the
M-track is halted behind the L cards in `PROGRESS.md` until L0–L6 complete.
M1-09 is SUPERSEDED by L1/L2 (its locale-init/fallback scope is folded there).

**Q110 ANSWERED (2026-12-16):** adopt the initiative default — drop `de` from
app locale init lists until a `de` catalog exists; keep the DB setup row
dormant. Status: answered (evidence in L0-01 German gap audit,
`docs/qa/loc-simplification/L0-INVENTORY.md` §B5).

**Q112 default accepted for L1 (2026-12-16):** shared `packages/l10n` package
with per-app ARB files (generated classes per app), unless objected later.

Q111 (central content-review queue retention after L3 inline tabs) remains
open on its stated default: keep only if pilot translation volume justifies it.
This entry supersedes the PROPOSED status of the 2026-12-11 block above; that
block is retained unchanged as the historical proposal.

## DECISION 2026-12-16 (v2) — Localization simplification v2 APPROVED (L-D1..L-D5)

Founder updated plan approved: `localization-simplification.md` v2 is the target
architecture. The L-D defaults in its §17 are adopted:

- **L-D1:** adopt the ARB static + DB-dynamic split (A static bundled Flutter ARB
  UI; B dynamic business content stays DB-driven).
- **L-D2:** drop `de` per Q110 (until a `de` catalog exists; DB row dormant).
- **L-D3:** central content-review queue kept for safety-critical fields only
  (Q111 default; inline tabs for the rest at L3).
- **L-D4:** gen-l10n in shared `packages/l10n` with per-app ARBs (Q112).
- **L-D5:** sequencing — L0/L1 now; L2 per-app migration; L5 legacy removal
  post-pilot only.

Q125 (outdated-translation marking verification on dynamic source edits) is an
L3-01/L0 follow-up, not L1 scope. This entry records approval of the v2 defaults;
the PROPOSED blocks above remain unchanged as history.

## DECISION 2026-12-16 — M-track UNHALTED at M1-04 (founder)

The localization static-UI objective is complete (L0-01, L1-01, L1-02, L2-01,
L2-02, L2-03 DONE; all three apps render UI text from bundled ARB with English
fallback and no backend dependency for UI strings). The M-track halt recorded
above is lifted.

**Sequence resumed:** M1-04 first (organisations schema expand → Java backfill →
founder review of the backfill report → enforce) to unblock the localization
dependencies L3-01 (needs M2-03) and L4-01 (needs M1-04), then M1-03 → M2-01 →
M2-02 → M2-03 → L3-01/L3-02; L4-01 after M1-04's enforce step; L5-01 (legacy
localization removal) after L3-01 + pilot soak; L6-01 after L5-01. M1-04's
enforce migration (NOT NULL organisation_id) is a separate step after founder
sign-off on the backfill report — expand/backfill alone does not enforce.

## DECISION 2026-12-16 — M1-04 backfill report APPROVED; enforce authorised (founder)

Founder sign-off on `docs/qa/m1-04/BACKFILL-REPORT.md` (57 workshops → 57
organisations, 40 owners, 17 no-owner warnings, jobs 1182/1188 linked):

- Backfill report **approved**; V164 enforce is authorised as the next step.
- No-owner orgs accepted as-is (owner assigned later by the platform console, M2).
- Slug rule confirmed (name-derived, `-2`/`-3` suffixes on collision, ≤120).
- The 6 unlinked `platform_jobs` are QA fixture debris to be removed before
  enforce (verify fixture signature first; never delete real-looking jobs).
- `platform_jobs.organisation_id` stays VARCHAR(36) index-only — no FK is
  possible across the VARCHAR/BINARY boundary (documented deviation accepted).

Sequence continues: M1-04b (V164 enforce + creation-path adaptation) → M1-03 →
M2-01 → M2-02 → M2-03 → L3-01/L3-02; L4-01 after M1-04 enforce; L5/L6 post-pilot.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.

## PROPOSED 2026-12-16 - Templates initiative added (awaiting founder approval)

`templates-redesign.md` prepared (TPL0-TPL7). Governance proposal (Q139): Platform
OWNER publishes global templates directly; other platform roles require approval;
org management publishes org templates; branch management publishes branch templates;
technicians never. Change-request tables and all validation gates preserved.
Ownership: PLATFORM (read-only to tenants) / ORGANISATION (all its branches) /
WORKSHOP (own branch only), single server-side availability predicate.
Stages optional; blocked road tests recorded, never shown as passed.
Pilot subset ~8-10 cards. No code changes until founder approves.

## DECISION 2026-12-16 (founder) - Automatic identifier and code generation (GLOBAL RULE)

All internal entity identifiers and machine-readable codes are generated by the backend.
Administrators/technicians never type technical IDs, codes, slugs or version numbers in forms.
- Existing generator patterns to reuse: UuidV7 (entities), JOB- reference (WorkshopJobAdminService.java:2577-2586), server-allocated version numbers, client UUIDv7 + idempotency for offline jobs (JC design).
- Preserve: existing codes/IDs, system enum codes, unit codes, external integration IDs, VIN/plate/DTC/serial/observations (business inputs, never auto-generated).
- Rename/translation never regenerates an identifier. Clone/duplicate mints new IDs only for new entities.
- API compat: removing code fields from request DTOs only after client rollout (server keeps accepting optional code during transition; ignores/deprecates later).
- Display generated IDs read-only (support/audit contexts only).
- No new ID service or table if existing UuidV7+repository patterns suffice.

### Module-wise inventory (read-only audit 2026-12-16)

| Entity | Manual today | Target |
|---|---|---|
| Category | REQUIRED code field (categories_screen.dart:460,474,547-553; server resolveCode MasterContentService.java:136,664) | Server-generated (e.g. CAT-<slug>-<suffix> or opaque) - form hides code |
| Inspection item | Editable code (auto-slug until touched, item_create_page.dart:80-95 _slugify/_codeTouched) | Generated; field read-only/absent |
| Option set / values | Server requires code (PlatformOptionSetService.java:118,231); client passes it | Generated; values get stable generated codes |
| Document type | Server requires code (DocumentTypeService.java:82,163) | Generated |
| Legacy reasons/equipment/dropdowns | create(code,...) legacy APIs (M2-03A surface) | Generated before/at migration to clean tables |
| Workshop | Already clean (name+email only, workshop_form.dart) | No change; slug stays platform-generated (M1) |
| Template / versions | TPL-30-GCC seed code only; versions server-allocated | Codes generated; version numbers backend-controlled (no change to existing seeded code) |
| Job / inspection | JOB- reference server-generated already | No change; offline client UUID + idempotency preserved (JC-05) |
| Measurement bands / evidence rules / stages / fields | Internal ids generated (UUID); no user code entry found | No change; verify no manual index fields |

Acceptance: no creation form contains a technical code/id/slug/version input; APIs accept absence; old clients sending codes still accepted during transition; regression tests per module.

### Card impact
O1-01, C1-01, C3-01, TPL1-01/TPL3-01 (as touched), JC-01 (compat), M2-03A (legacy codes) gain "identifier generation" scope; no new initiative. QA: forms-hidden + API-optional + uniqueness/immutability/concurrency tests.
