Status: DRAFT, last updated 2026-12-16

# Enterprise Inspection Templates — Simplification, Redesign and Enterprise Integration (Initiative TPL0–TPL7, PROPOSED)

Founder brief (2026-12-16). Replaces the TPL-00 placeholder (read-only review) with a
specified, dependency-driven initiative. Read with M1 (tenancy), M2 (permissions),
`localization-simplification.md`, `option-sets-redesign.md`,
`categories-items-redesign.md`, `technician-job-creation.md`, `technician-redesign.md`,
`reports-documents-redesign.md`, `reconciliation-audit.md`.

## A. Current state (verified from code this pass)

- **Services:** `templates/WorkshopTemplateService.java` (14tx, raw JDBC over
  `platform_templates/_versions/_items/_categories`), `templates/config/PlatformTemplateService.java`
  (12tx), shared `templates/config/TemplateRepository.java`.
- **Builders:** platform `client/apps/platform_admin_app/lib/src/features/templates/{templates_page,template_builder_page,template_diff}.dart`;
  workshop `client/apps/workshop_admin_app/lib/src/features/templates/{templates_tab,template_builder_page,template_builder_panes,template_version_view_page}.dart`
  → two independently implemented editors.
- **Versioning:** template → versions (`current_published_version_id`, status DRAFT/PUBLISHED/ACTIVE),
  items pinned by `item_version_id` (`WorkshopTemplateService.java:135-150,300-310`).
- **Published-item validation:** workshop path enforces (`:247-259` "Only approved, published
  master item versions can be added"); **platform path has no equivalent check found** (grep) —
  corroborates brief §13.
- **Inclusion flags:** workshop saves `included` for categories+items and filters execution
  (`:274-297,329,545-546`); platform-side treatment not found in same grep → inconsistency plausible
  (brief §14), exact platform behaviour to be proven in TPL1-01 card.
- **Governance:** change-request table `platform_change_requests` (V100:287) + approve/reject with
  "proposer of a change cannot approve it" (`PlatformTemplateService.java:251-283`) → a single
  Platform Admin cannot publish global templates (brief §12 problem confirmed by code).
- **Tests:** `UnifiedTemplateWorkflowIntegrationTest`, `WorkshopTemplatesHttpCoverageTest`,
  `PlatformTemplateService{,Branches}Test`, `TemplateRepositoryTest` (5 files).
- **Seed:** `TPL-30-GCC` in `DefaultChecklistSeeder.java:458-468` (idempotent count check).
- **Job/technician chain:** template version → job (`template_version_id`) → lazy checklist snapshot
  (`TechnicianInspectionService.java:1032-1036`) → report snapshot.
- **Supplied audit T1–T11: NOT VERIFIABLE here** — the audit document is not in this conversation.
  TPL0-01 re-verifies each finding against the repo before any card claims it; nothing below
  depends on an unverified T-finding.

## B. Gap list

| Kind | Items |
|---|---|
| Missing | Organisation template ownership; availability rule for org templates; shared editor; stage configuration; platform-side published-item validation; consistent inclusion; usage info in list |
| Partial | Clone exists workshop-side (verified `:521-605`); preview (workshop page only); self-service eligibility via `self_service_enabled` (JC-03, M1 card); governance needs second admin |
| Needs refactor | Two editors (shared extraction); status-filter API restriction; `job.scope/service_type` mapping (audit item — investigate, do not call a defect yet) |
| Keep as is | Immutable published versions, item-version pinning, change-request tables, translation gates, test suite, TPL-30-GCC seed |

## C. Target design

1. **Ownership (3 scopes):** extend existing columns (M1 org foundation): template `scope` already
   PLATFORM|WORKSHOP in queries (`WorkshopTemplateService.java:82-85` area) → add ORG scope value and
   `organisation_id` on `platform_templates` if not present (check existing schema first — do not
   duplicate ownership columns). Global read-only to tenants; ORG visible to its branches; WORKSHOP
   private. Server-side filtering only.
2. **One availability rule** (single SQL/service predicate): published AND (scope=PLATFORM OR
   (scope=ORG AND org=token.oid) OR (scope=WORKSHOP AND workshop=token.wid)) AND not retired.
3. **Clone** into caller's permitted scope: new identity, draft, pinned published item versions only,
   ordering preserved, translations revalidated, source provenance recorded (`source_template_id`),
   no cascading updates, no historical data copied.
4. **Shared editor** in packages or a shared widget set consumed by both apps with per-app shells
   and capabilities from backend (not client flags). Five-step flow (basics → content → sequence →
   availability → preview/publish) as brief §6.
5. **Templates compose, never redefine:** no template-level item config overrides v1; item changes
   go through Master Library versions (C/O initiatives).
6. **Stages:** optional, template-level ordered stage groups with prerequisite completion, safety
   gates, blocked reasons. Simplest representation compatible with template versions and job
   snapshots: stage rows referencing ordered categories (new `platform_template_stages`, names
   configurable, no hardcoded discipline names). Road-test safety per brief §10 (never mark blocked
   as passed; no device operation while driving; completion ≠ roadworthiness).
7. **Governance (PROPOSED, founder decision Q139):** OWNER publishes global directly; other
   PLATFORM roles need approval; ORG_OWNER/ADMIN publish org templates; WORKSHOP_ADMIN publishes
   branch templates; technicians never. Keep change-request tables and all validation gates.
8. **Immutability:** templateVersionId alone is insufficient (reconciliation §5): job snapshot at
   creation must include full resolved config (items, options, bands, units, evidence, translations,
   stages). Owned by M1-12/JC-05; templates initiative only consumes it (TPL5-01 verifies).
9. **Preview:** shared technician rendering component, in both apps, never creating records.
10. **Retirement:** existing mechanism + impact card (active jobs, self-service flag, consequences);
    historical versions referenced by inspections are never deleted.

## D. Data model (verify existing first; minimum changes)

| Version (proposed, renumber max+1) | Change |
|---|---|
| next | `platform_templates.organisation_id BINARY(16) NULL FK` (if absent) + scope CHECK includes 'ORG' (inspect existing scope column before adding) |
| next | `platform_template_stages(id, template_version_id FK, code, name, sort_order, prerequisite_stage_code NULL)` |
| next | `platform_templates.source_template_id BINARY(16) NULL` (clone provenance) |
| next | `platform_template_versions.self_service_enabled` (if not covered by JC-03's column on versions) |

No new template engine, no duplicate item storage. Expand→backfill (existing rows → WORKSHOP/PLATFORM as today)→enforce.

## E. Backend design

- `TemplateAvailabilityService` (new, single predicate used by job create, self-service list, builder browse).
- `WorkshopTemplateService`/`PlatformTemplateService` converge on shared `TemplateCommandService`
  (create/draft/save/clone/publish/retire) with capability checks; keep thin controllers per app.
- `TemplateStageService` (validate prerequisite DAG, no cycles, stage↔category mapping).
- Platform publish path gains the same published-item + inclusion validation as workshop (TPL1-01).
- Job creation: template selection uses availability rule; snapshot at creation (M1-12).

## F. API contract (changes only)

| Endpoint | Change |
|---|---|
| `GET /workshop/templates` (+versions) | Add ORG-scope templates to result; `scope` filter accepts ORG |
| `POST /workshop/templates/{id}/clone` | Allowed for PLATFORM+ORG sources per caller scope (already exists workshop-side) |
| Platform template publish/approve | Per governance decision (Q139) |
| `GET /workshop/templates/versions` (status filter) | Fix over-restricted filter (TPL3-02, investigate first) |
| `GET /technician/template-versions/available` (JC-03) | Uses same availability rule + branch assignment (management-controlled) |
| New stages: `PUT /workshop/templates/draft` payload gains `stages[]` | Backward compatible optional field |

## G. Business rules (testable)

1. Visibility predicate §C.2 applies everywhere server-side; cross-tenant id → neutral 404.
2. Global template cannot reference tenant-private item versions (ownership validation, brief §4).
3. Clone independent: edit source after clone → clone unchanged.
4. Publish validates: all included items are published+authorised versions, translations ready, stages acyclic, ≥1 included item.
5. Included flag is one model: execution content = exactly included items/categories (§14).
6. Published version immutable; new version explicit; no auto-upgrade of jobs (existing-job upgrade deferred).
7. Retired template: no new jobs; historical intact; offline cached versions reconcile per approved policy (Q140).
8. Self-service default disabled; only manager-enabled versions appear to technicians; technician branch fixed (management decision 2026-12-16).
9. Blocked road test: recorded reason required; report shows blocked ≠ passed.
10. Stages: prerequisite stage must be complete (or authorised exception with reason) before next stage items are executable.

## H. Background jobs / events / schedulers

None new. Audit events: TEMPLATE_CLONED, TEMPLATE_PUBLISHED (existing), STAGE_BLOCKED_RECORDED via M2 unified audit writer.

## I. Client work per app

| App | Work |
|---|---|
| platform_admin | Builder simplification to 5-step flow (shared editor); stage config UI; preview reuse; usage columns in list |
| workshop_admin | Same shared editor with branch/org capabilities; clone from global/org; availability display |
| technician | No template management; consumes checklist (stages render as grouping per T-10); self-service picker shows only manager-enabled templates for assigned branch |

i18n: en keys via L-initiative ARB; no new translation system.

## J. Security and tenancy

Authz matrix (target): PLATFORM_OWNER = all; PLATFORM_BILLING/SUPPORT_RO = none (not content roles);
ORG_OWNER/ORG_ADMIN = org templates CRUD+publish, global read+clone; AREA_MANAGER = branch-visible
templates read, branch template edit only if granted (default no); WORKSHOP_ADMIN = branch templates
CRUD+publish, org/global read+clone (if org allows); TECHNICIAN = read self-service eligible only.
Tenant isolation tests required for every row. Concurrency: version-based conflicts on draft save.

## K. Observability

Counters: template_clone{scope}, template_publish{scope,result}, availability_query_ms. No analytics infra.

## L. Tests (brief §25 matrix, condensed into card acceptance)

Unit: availability predicate (3 scopes × published/retired × cross-tenant), stage DAG validation,
inclusion filtering. Integration: platform publish validation parity; clone independence;
job creation from each scope; snapshot integrity vs master edits (with M1-12); retirement;
self-service eligibility; offline execution of cached template; report reflects stage blocked.
Widget/golden: shared editor steps per app shell; preview. Security: unauthorized publish per
role matrix row. Migration: org scope backfill on seeded multi-scope data.

## M. Rollout

Order TPL1-01 → TPL2-01 → TPL3-01 → TPL4-01 → TPL5-01 → TPL6-01 → TPL7-01. Behind scope-availability
predicate (default all existing behaviour unchanged: PLATFORM/WORKSHOP visible exactly as today).
Rollback: new columns nullable; feature toggles per card; no destructive migration before TPL7.

## N. Acceptance criteria

☐ Availability rule single source and tested per scope ☐ Platform path enforces published-item+inclusion like workshop ☐ One shared editor used by both apps with backend capabilities ☐ Clone independent + provenance ☐ Stages optional, acyclic, safety-gated, no hardcoded discipline names ☐ Blocked road test never appears passed ☐ Governance per founder decision recorded ☐ Snapshot immutability verified with M1-12 ☐ Retirement impact shown, historical versions intact ☐ Self-service only manager-enabled, assigned branch only ☐ No duplicate cards with M/L/O/C/JC/T/R (cross-refs listed) ☐ All brief §25 test rows pass.

## O. Agent task cards (~1 dev-day each; TPL0-01 audit verified first)

| ID | Phase | Title | Depends on | Notes |
|---|---|---|---|---|
| TPL0-01 | TPL0 | Audit re-verification T1–T11 against repo | — | Replaces TPL-00 placeholder; output = findings table CONFIRMED/CORRECTED/NOT VERIFIABLE |
| TPL1-01 | TPL1 | Platform published-item + inclusion validation parity | TPL0-01 | Fixes §13/§14 inconsistency |
| TPL1-02 | TPL1 | Governance decision record + publish restrictions | TPL0-01, Q139 | No table removal |
| TPL2-01 | TPL2 | Org template ownership scope + availability service | M1-04, TPL1-01 | Single predicate |
| TPL2-02 | TPL2 | Clone into permitted scope + provenance | TPL2-01 | |
| TPL3-01 | TPL3 | Shared editor extraction (one implementation) | TPL2-01 | No abstraction framework |
| TPL3-02 | TPL3 | List/detail usage info + status-filter API fix | TPL0-01 | Investigate first |
| TPL4-01 | TPL4 | Stage configuration (schema+validator+UI) | TPL3-01 | Optional stages |
| TPL4-02 | TPL4 | Road-test safety handling | TPL4-01 | Recorded reasons |
| TPL5-01 | TPL5 | Job/technician integration + snapshot immutability verify | M1-12, JC-03, TPL2-01 | Consumes, not duplicates |
| TPL6-01 | TPL6 | Report integration fixtures | R1-01, TPL4-01 | Stage display |
| TPL7-01 | TPL7 | Cleanup + full QA | TPL1-01..TPL6-01 | Consumer grep per removal |

Cross-initiative ownership: M1 (org columns/JWT), M2-03A (master data), L (ARB strings),
O (options), C (items), JC (self-service fields), T (technician execution), R (report) —
this initiative owns only template-level composition, availability, stages and governance.

## P. Pilot-essential scope

TPL0-01, TPL1-01, TPL2-01, TPL2-02, TPL3-01 (minimal shared editor), TPL3-02, TPL4-01/02 if stages included in pilot offering, TPL5-01. TPL6-01 verification within pilot report tests. TPL7 post-pilot cleanup.
Effort: ~8–10 cards pilot; remaining 2–4 post-pilot. Estimates folded into reconciliation totals.

## Q. Remaining founder decisions

- Q139 Template publication governance (brief §12 proposal): OWNER direct publish, others approval; confirm.
- Q140 Offline-created jobs on retired templates: reconciliation policy (accept with retained config vs block with recovery). Default: accept if snapshot was created before retirement; block new.
- Q141 Stages in pilot offering or post-pilot? Default: ordered categories for pilot; stages post-pilot unless a pilot service needs them.
- Q142 AREA_MANAGER template edit rights (default: read-only).
- Q143 `job.scope/service_type` mapping semantics (audit item) — fix vs keep after TPL0-01 evidence.

## Append 2026-12-16 (founder decision): automatic identifier generation

Applies to this initiative's entities: technical code/id/slug/version inputs are removed from forms
and generated server-side (see 00-decisions.md inventory). Rename/translation never regenerates ids;
existing codes preserved; clone/duplicate mints new ids for new entities only.
