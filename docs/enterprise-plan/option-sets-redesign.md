Status: DRAFT, last updated 2026-12-11

# Enterprise Inspection Options & Reference Taxonomy — Simplification (Initiative O0–O7, PROPOSED v2)

Full-coverage rewrite against the founder brief (27 sections). Verified evidence
from code reads 2026-12-11. **PROPOSED — founder approval required before O1.**
Read with `localization-simplification.md` (L) and `categories-items-redesign.md` (C).

## §1 Objective
Keep business inspection vocabularies as first-class reusable master data; remove
system-status/enum administration from business UI; backend remains sole authority
for statuses/enums. One merged storage spine, no duplicate stores.

## §2 Existing architecture (verified)
- Tables: `platform_option_sets`/`platform_option_values` (V100:91,106),
  `platform_issue_fields`/`platform_issue_field_options` (V100:123,149); merged via
  Java migration `V134__Option_set_taxonomy_merge`. Sets carry `set_kind`,
  `domain_key`, `code_locked` (`OptionSetRepository.java:31-57`).
- Write path: `masterdata/config/PlatformOptionSetService` — create/update/retire
  **unconditionally throw** `OPTION_SET_BACKEND_DEFINED` (`:68-101`); value ops work
  (add `:106`, update `:134`, retire-with-replacement `:161-196`, reorder `:196`);
  `OPTION_SET_CODES_LOCKED` (`:204-205`).
- Lifecycle audit: `valueInUse` counts only `platform_issue_field_options`
  (`OptionSetRepository.java:198-203`); `replaceInUse` rewrites **future links only**
  (`:205-224`); historical answers store option codes in pinned snapshots
  (`TechnicianStore.java:111,132`; snapshot pin `TechnicianInspectionService.java:1032-1036`).
- Taxonomy: `reference/ReferenceTaxonomy.java` status types (`:41-58`, map `:75+`),
  SEVERITY `:61`, MEASUREMENT_UNIT `:64`; backend-defined sets code-locked (`:124-125`);
  `ReferenceSeeder` upserts with `code_locked` (`:70-82`).
- Consumers: option-sets page (3 tabs checklist/statuses/enums,
  `option_sets_page.dart:25-35`), item field picker saves create calls (`:274`),
  unit picker (`item_parameter_pickers.dart:47`), field option-set picker
  (`item_fields_section.dart:867`), technician checklist joins (`TechnicianStore.java:476-508`),
  reports/analytics read stored codes (2e §3), governance health links
  (`config_health_page.dart:18`). Client cache: `packages/reference_data` (ETag).
- **Dependency map:** create (PlatformOptionSetService, currently blocked) → values
  (same service) → issue fields link (`platform_issue_field_options`) → item version
  draft (MasterContentService/PlatformItemService) → template version pins item version →
  job snapshot pins checklist JSON (incl. option values) at first technician fetch →
  answers store codes → reports render snapshot labels. Translations: OPTION_SET/
  OPTION_VALUE dynamic rows via translation pipeline (L-initiative), served localized.

## §3 Three responsibilities (target separation, same tables)
A. **Business options** (`set_kind` BUSINESS/CHECKLIST incl. legacy SEVERITY/UNIT/YES_NO
   catalogue sets per taxonomy comment): admin-managed via Inspection Options.
B. **System statuses** (job/review/publication/workshop/sync/evidence/template/delivery/
   translation/document/consent — `ReferenceTaxonomy.java:41-58`): backend-defined codes +
   transitions; no admin mutation APIs in UI; writes stay platform-service-internal.
C. **System enums** (roles, result types, input/evidence types, measure directions,
   content types, grades): code only, read-only reference exposure where UI needs labels.

## §4 Rename: "Inspection Options" in Master Library
Route/title rename in platform app (`/checklist/option-sets` path kept for deep links,
label changes — same pattern as other renames in this codebase). Sits with Categories /
Items / Templates. No internal terms (set_kind/domain_key) in primary UI.

## §5 Listing design
Columns: name, description, value count, active/inactive, SYSTEM/CUSTOM badge,
usage count (fields+templates via `optionSetInUse` counts extended), translation
completeness %, owner scope (Platform/Tenant), updated date. Search/filter by
kind/status/scope, sort by name/usage/updated. Progressive disclosure: dependency
details in detail pane, not the table. Responsive: master-detail collapses to
stacked on phone widths (existing PtShell patterns).

## §6 Custom creation (fix the dead button)
Enable create for BUSINESS kind only: name, code (validated: slug-format, reserved
prefixes rejected, scope-unique), description, values[] (label, code auto/stable,
order), translations per language (or draft-untranslated allowed), active flag.
Duplicate name/code/value → structured 422 with field issues (existing problem shape).
STATUS/ENUM creation attempts → 422 `OPTION_SET_BACKEND_DEFINED` (kept, now truthful).
UI create flow exists partially (`option_sets_page.dart:274` calls createOptionSet) —
backend was the blocker; O1 unblocks, O2 polishes.

## §7 System-defined vs custom
Capabilities computed server-side per set (`canEditValues, canRetire, canDuplicate,
lockedReason`) returned in DTO — UI renders only allowed actions (no hardcoded lock
lists in client; taxonomy constants remain server source). System sets: value
*labels/order* editable only where today allowed per-kind (O1 preserves today's
add/update/reorder behaviour for catalogue sets SEVERITY/UNIT/YES_NO; STATUS/ENUM
values locked). Custom sets: full lifecycle; codes immutable after first use
(label edits never change code — stored answers key on code).

## §8 Item-field integration
Field editor option source: [Existing set (search+preview values)] ·
[New reusable set (inline create, lands in library)] · [Field-specific set]
(domain_key `FIELD:{fieldId}`, hidden from global listing). Unit picker already
backed by UNIT set (`item_parameter_pickers.dart:47`). Shared-set change warning
shows usage count before save. Field types unchanged (no new input types).

## §9 Field-specific options
Reuse same tables via `domain_key` convention (no new storage, no JSON arrays).
Decide in O3-02 card: ship with inline-create flow (recommended — the picker
already distinguishes source; cost is one convention + listing filter).

## §10 Templates
Picker previews values; publish gate unchanged (retired-items check
`WorkshopJobAdminService.java:1707-1711`); shared-set edits affect **drafts and
future snapshots only** — published template versions pin item versions whose
snapshots froze values at job start. Template update-to-newer-item-version stays
explicit (C-initiative §15/C5).

## §11 Safe value lifecycle
Create/edit-label/reorder/activate/deactivate/retire/replace — with dependency
panel before retire (fields/templates/jobs counts) and replacement required when
`valueInUse` (existing `:161-196` semantics preserved + structured payload).
**replaceInUse audited:** rewrites `platform_issue_field_options` future links only
(`OptionSetRepository.java:205-224`); historical answers (codes in snapshots/
assessments) untouched — proven by O4 fixtures. Soft retirement (status) everywhere;
hard delete only when valueInUse=false and set is custom-unused.

## §12 Statuses/enums administration removal
Remove Status/Enum tabs from UI (O2). Backend taxonomy + read APIs retained
(`/reference/*` reads for all apps; write APIs already platform-only and stay so,
minus any dead transition mutations found in O6 audit). Presentation config
(labels/colors/icons): keep backend defaults frozen; white-label presentation
customization **deferred** (M4 follow-up candidate, controlled properties only —
never codes/transitions/authorization).

## §13 API consolidation
Target: one authoritative write API for business options
(`PlatformOptionSetController` becomes the only write surface; MasterContentService
legacy dropdown writes retire with V169/M2-03). O6 audit enumerates: duplicate
writes, unused transitions, impact endpoints, dropdown leftovers — each verified
consumer-free (apps, tests, scripts) before removal; deprecation = 410 window
for external-facing paths. Errors: structured problem codes everywhere
(`OPTION_IN_USE` gains dependency payload, §11).

## §14 Database strategy
Keep merged tables (V134 already merged). Minimum changes: O5 adds
`organisation_id NULL` (NULL=platform-global) + index; uniqueness becomes
**(code, scope)** — enforced in service + unique index on `(organisation_id, code)`
with NULLS-first handling per MySQL semantics (validate in card). Seeder overlap:
ReferenceSeeder (taxonomy) vs DefaultChecklistSeeder (content) — C7 restricts
seeders to bootstrap; startup upserts must never overwrite custom sets (code-prefix
reserve rule in O1 validation).

## §15 Localization integration
Option labels are dynamic content: OPTION_SET/OPTION_VALUE translation rows via
L-initiative pipeline (inline tabs in Inspection Options editor O2, auto-translate,
review states, outdated marking on label edit). Static UI strings in the renamed
module follow L1 ARB. Fallback: source-language label when translation missing
(never blank — aligns T-G5 fix).

## §16 Technician integration
Snapshot already pins values+labels at checklist build (`TechnicianStore.java:476-508`);
offline unaffected by later set edits. Retired values in an in-progress snapshot
remain selectable (snapshot is frozen) — sync validates against snapshot, not live set.
Technician client unchanged except label source (dynamic rows already localized).

## §17 Workshop Admin integration
Job create/template pickers consume same sets (global + own-tenant in O5);
review/report screens show snapshot labels. Reference caching: M1-10 persisted
store (already planned) covers taxonomy freshness; workshop app gets **no** option
management UI (tenant custom sets managed in workshop org settings? — **deferred**:
O5 puts tenant set management in workshop app Org section; default scope: platform-only authoring in v1 of O5, tenant authoring follows with M2 permissions).

## §18 Multi-tenancy ownership (O5)
Platform-global (NULL) vs tenant-owned sets; visibility
`org IS NULL OR org = token.oid`; edit rights: platform sets platform-only,
tenant sets tenant OWNER/ADMIN only; duplicate-to-customize supported;
cross-tenant ids → neutral 404; suspended org: sets frozen (read-only, like jobs);
deleted org: sets cascade with org (hard delete at M6-09), historical jobs retain
snapshot labels regardless.

## §19 Subscription/white-label compatibility
Plan features (M5 V177 columns): custom option sets = Growth+ (proposed, Q122-adjacent);
tenant terminology = tenant sets; report presentation = M4. No independent
checks inside this module — EntitlementService (M3) is the only gate.

## §20 Reporting & history
Reports render snapshot labels/codes (unchanged); renames apply to future snapshots
only; analytics group by code (stable). Localized re-render of historical reports
uses current translations for labels but original codes/results — explicit
`reportLanguage` param (L §10), never silent rewrite.

## §21 Security & audit
Platform-only writes today (`PlatformOptionSetController` platform-gated);
O5 adds tenant-owner checks in service (path org ≠ token oid → 404).
Concurrent edits: optimistic version on sets (existing `version` cols) → 409.
Audit: create/update/retire/replace/duplicate via M2 unified writer.

## §22 Roadmap O0–O7 (objectives in §4 table of v1, kept)
O0 audit sign-off · O1 kind-aware writes + capabilities · O2 UI rename/listing/flows ·
O3 item/template integration + field-specific · O4 integrity regression pack ·
O5 tenant ownership · O6 legacy cleanup · O7 full QA. Dependencies: O1 after M2-03
starts (shared MasterContentService surface); O3 with C3-02/C4-01; O5 with M1-04/O5-01 alignment.

## §23 Testing
API matrix per kind (create/update/retire × BUSINESS/STATUS/ENUM × CUSTOM/SYSTEM);
replace-in-use fixture (field repoints, historical answer unchanged — byte-diff);
snapshot freeze (edit set after job start → technician still sees old values offline);
tenant isolation (other org's set 404, platform set immutable by tenant);
4-locale label rendering + RTL; publish-gate with retired values; duplicate-code
concurrency (parallel creates → one 409).

## §24 Principles
As brief §24 — business value first, stable codes, backend-locked semantics,
one write API, no speculative tenant features before O5.

## §25 Master-plan integration
Foundational now: O0–O2 (fix dead create, remove misleading tabs). With M2-03: O1/O6 shared surface.
With L3: O2/O3 translation tabs. With M1: O5 ownership. With C3/C4: picker/preview.
Deferred: presentation customization, tenant authoring UI polish.

## §26 Deliverables checklist
Assessment §2 ✓ · Business value §1/§3 ✓ · Defects §2 ✓ · Target+deps §3/§2 ✓ ·
KEEP/REMOVE matrix (v1 §3, retained) ✓ · UI structure §4/§5 ✓ · Item/template integration §8/§10 ✓ ·
Ownership §7/§18 ✓ · API plan §13 ✓ · DB/migration §14 ✓ · Historical preservation §11/§20 ✓ ·
Localization §15 ✓ · Technician offline §16 ✓ · Tenant isolation §18 ✓ · Subscription/white-label §19 ✓ ·
Roadmap §22 ✓ · Testing §23 ✓ · Risks/rollback §7-v1+§11 ✓ · Decision log §27 ✓ · Master plan §25 ✓

## §27 Decision log (proposed)
| # | Decision | Default |
|---|---|---|
| O-D1 | Adopt Inspection Options rename + kind separation | Recommended: yes |
| O-D2 | Field-specific via domain_key reuse (Q114) | Recommended: yes, in O3 |
| O-D3 | Tenant sets: duplicate-to-customize only (Q115) | Recommended: yes |
| O-D4 | Retire requires replacement when in use (Q116) | Recommended: yes (current behaviour) |
| O-D5 | Presentation customization deferred beyond M4 scope | Recommended: defer |

Cards (PROPOSED in PROGRESS.md): O0-01, O1-01, O1-02, O2-01, O2-02, O3-01, O3-02, O4-01, O5-01, O6-01, O7-01.

## §28 Brief-coverage map (checked 2026-12-11 against founder brief §§1–27)

| Brief § | Doc § | Verdict |
|---|---|---|
| 1 Objective | §1 | FULL |
| 2 Existing architecture | §2 | PARTIAL → completed below |
| 3 Three responsibilities | §3 | FULL |
| 4 Rename to Inspection Options | §4 | PARTIAL → placement specifics below |
| 5 Management UI/listing | §5 | PARTIAL → responsive/progressive-disclosure specifics below |
| 6 Custom creation | §6 | FULL (validation list §6; examples Paint/Battery in brief → O2 test fixtures) |
| 7 System vs custom | §7 | FULL |
| 8 Item integration | §8 | FULL |
| 9 Field-specific options | §9 | FULL (domain_key reuse, deferred-or-now = O3-02) |
| 10 Templates | §10 | FULL |
| 11 Safe lifecycle | §11 | FULL (replaceInUse audited) |
| 12 Status/enum mgmt removal | §12 | FULL (presentation deferral) |
| 13 API simplification | §13 | PARTIAL → endpoint audit specifics below |
| 14 Database strategy | §14 | FULL |
| 15 Localization | §15 | FULL |
| 16 Technician | §16 | FULL |
| 17 Workshop Admin | §17 | PARTIAL → consumption specifics below |
| 18 Multi-tenancy | §18 | FULL |
| 19 Subscription/white-label | §19 | PARTIAL → differentiator defaults below |
| 20 Reporting/history | §20 | FULL |
| 21 Security/audit | §21 | PARTIAL → concurrent-edit specifics below |
| 22 Roadmap O0–O7 | §22 | PARTIAL → per-phase risks/rollback below |
| 23 Testing | §23 | FULL |
| 24 Principles | §24 | FULL |
| 25 Master-plan integration | §25 | FULL |
| 26 Deliverables 1–20 | §26 checklist | PARTIAL → items 2/3/4 specified below |
| 27 Execution (read-only first) | header | FULL |

### §2 completion — remaining inventory
- **ReferenceEnums** (`reference/ReferenceEnums.java`): wire-code enums whose names
  ARE the codes (`:6` "no renames") — JobStatus `:13`, ReviewStatus `:22`,
  PublicationStatus `:26`, DocumentStatus `:30`, SyncStatus `:34`, EvidenceStatus `:38`,
  TemplateStatus `:42`, WorkshopStatus `:46`, ChecklistStatus `:51`, HealthStatus `:55`,
  PlatformChipStatus `:59`, DeliveryStatus `:63`, ConsentStatus `:67`, ContentType `:71`,
  TranslationStatus `:75`, InputType `:79`, MeasurementDirection `:83`, DocumentTypeStatus `:87`, Role `:91`.
  These are the §3C category; taxonomy kinds map onto them via `ReferenceTaxonomy` STATUS_TYPES.
- **Seeder overlap:** `DefaultChecklistSeeder` writes measurement bands with
  direction codes (`HIGHER_IS_BETTER`/`LOWER_IS_BETTER`, `:289-321`) matching
  MeasurementDirection enum; `ReferenceSeeder` owns taxonomy sets incl. UNIT/SEVERITY
  catalogue sets — overlap is bands-vs-units naming only, no duplicate set definitions found.
- **Dependency map:** create (blocked today) → values → issue-field links →
  item draft (MasterContentService) → template version pins item version →
  job snapshot pins checklist JSON → answers store codes → reports render snapshot labels.
  Translations ride OPTION_SET/OPTION_VALUE dynamic rows (L-pipeline).

### §4/§5 completion — placement + responsive specifics
Module sits in Master Library tab bar beside Items/Categories/Templates
(today: `checklist_tab_bar.dart:14` already routes `/checklist/option-sets`).
Listing columns per brief §5 verified feasible from existing DTOs + usage counts
(`countValues` exists `OptionSetRepository.java:234-239`; field-usage via optionSetInUse
counts extended in O1-02). Responsive: PtShell rail/dock (600/1024/1440) applies;
master-detail collapses to stacked list→detail on phone.

### §13 completion — API audit specifics
Write surface today: `PlatformOptionSetController` (platform/master/option-sets:
CRUD+values+retire+reorder) + legacy dropdown writes inside `MasterContentService`
(reasons/equipment/dropdowns JPA — retire with V169/M2-03, not here) +
`ReferenceController` taxonomy writes (platform-only, kept). Unused-transition APIs:
none found in option-set controller (no transition endpoints exist — statuses have
no transition API today, verified by controller method list in O0).
Consolidation = keep PlatformOptionSetController as sole business-options write API;
taxonomy writes stay in ReferenceController (different responsibility, §3).

### §17 completion — workshop consumption (verified)
Workshop app does **not** manage option sets (no option-set screens; template builder
consumes published items only). Consumption is indirect: template selection in job
creation (published versions only), review screens render snapshot labels, dashboards
filter by status codes. Taxonomy persistence gap = M1-10 (in-memory store) — integrated, not duplicated. Tenant authoring UI deferred to O5/workshop Org section (§17 doc).

### §19 completion — differentiators (proposed defaults)
Paid differentiators (founder-confirm): tenant custom sets (Growth+), custom
templates (Growth+), multilingual business content (all plans, dynamic pipeline),
controlled report presentation (M4). No tiers invented beyond M3 plan columns (§D V177 pattern).

### §21 completion — concurrency
Sets/values carry `version` columns (existing pattern); O1 adds optimistic-lock
checks on update/reorder (409 `VERSION_CONFLICT` via shared ApiException factory);
duplicate-submission handled by idempotency keys where client supplies them
(existing platform pattern), else unique-constraint 409s mapped structured.

### §22 completion — per-phase risks/rollback (condensed)
O0: risk = missed consumer → grep-zero rule. O1: risk = loosening locks → kind matrix tests; rollback = flags per kind.
O2: risk = dead actions remain → acceptance grep. O3: risk = picker regression → goldens.
O4: risk = historical drift → byte-identical fixtures; rollback = revert (no data touched).
O5: risk = cross-tenant leak → isolation suite; rollback = ignore new column.
O6: risk = hidden consumer → 410 window first. O7: regression only.

## Append 2026-12-16 (founder decision): automatic identifier generation

Applies to this initiative's entities: technical code/id/slug/version inputs are removed from forms
and generated server-side (see 00-decisions.md inventory). Rename/translation never regenerates ids;
existing codes preserved; clone/duplicate mints new ids for new entities only.
