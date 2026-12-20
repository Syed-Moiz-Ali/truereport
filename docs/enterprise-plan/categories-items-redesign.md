Status: DRAFT, last updated 2026-12-11

# Enterprise Master Library — Categories & Inspection Items Redesign (Initiative C0–C8, PROPOSED v3)

Full-coverage rewrite against the founder brief (32 sections). **PROPOSED —
founder approval required before C1.** Read with `option-sets-redesign.md` (O),
`localization-simplification.md` (L), M2-03 (backend split it completes).

## §1 Objective
Configurable inspection-content engine: admins design complete workflows without
developer releases, for used-car companies, dealerships, fleets, rental firms,
workshops, and independent inspectors — same platform, tenant-owned content (C6).

## §2 Existing implementation (verified)
- **Categories:** flat, status-only lifecycle (ACTIVE/DRAFT/RETIRED check in
  `MasterContentService.java:167`), **no versioning** — update mutates live row
  (`:178-185`), activation gate `requireOverlaysApproved` (`:171-174`), retire
  blocked while items exist (`:189-195`), legacy `nameAr/labelAr` folded in
  (`mergeLegacy :145-151`).
- **Items:** versioned (single-draft `PlatformContentStore.java:355-356`,
  `requireDraft :488-493`); config split-brain — JSON columns
  (`result_options_json, severity_policy_json, applicability_json,
  reason_codes_json, equipment_ids_json` + `evidence_requirement, min_photos,
  note_requirement`, `PlatformContentStore.java:330-331,408-410,503-505`) alongside
  relational issue fields/measurement bands/evidence rules consumed at snapshot
  build (`TechnicianStore.java:439-508`). Overlaps: result options (JSON vs
  field option sets), evidence minimums (scalars vs evidence rules).
- **Wizard:** 6 steps `basics/content/evidence/fields/bands/review`
  (`item_edit_page.dart:24-30`), URL steps, **per-step saves** (`:120-124`).
- **Capabilities present:** multi-point + `maxTyreAgeYears`
  (`item_create_page.dart:43,173-184`; edit `:802-803,1052-1071`), guide images,
  equipment refs, safety-critical flag+listing (`master_library_screen.dart:724,877`).
  **No technician preview** in editor (grep-verified).
- **Seeder:** idempotent GCC 6-cat/30-item bootstrap (`DefaultChecklistSeeder.java:27-31,229-231`).
- **B-G4/M2-03 overlap:** MasterContentService hybrid (legacy JPA reasons/equipment/
  dropdowns/localized + ItemConfigRepository `:69-76`) — C2 completes its masterdata part.

## §3 Product hierarchy (target, unchanged from today)
Categories → Items → Options (O) → Templates → Jobs → Reports. No nested categories.

## §4 Categories module (target)
Lightweight list: name, item count, status, translation readiness, owner scope,
updated. Inline create (code auto-slug, name, order, optional description +
translations), edit, reorder, search/filter, usage drill, safe retire (guard kept).
Simple mode is one small form — **no wizard**.

## §5 Category translation dead-end fix (C1-01)
Root cause §2: no draft isolation; activation gate strands edits.
**Design:** category edits write a **draft revision** (overlay set versioned by
status transition): ACTIVE row untouched until activation approves overlays;
draft discardable; retire allowed for unused drafts; blocked actions return
structured problems naming the exact missing locales/next action. En-opzione:
single-row + discard endpoint (rejected — weaker, diverges from item model).
Gate semantics preserved: activation still requires approved overlays (`:171-174`).

## §6 Intelligent creation via presets (principle)
Presets are UI configuration shortcuts over the one domain model — no new engines,
tables, or per-preset result logic. Advanced = expandable sections in any preset.

## §7 Visual preset
Shows: instructions, condition/damage option set (multi-select where field type
supports), severity policy, damage-location issue field, photo-on-finding evidence,
optional video, corrective-action field. Hides: measurement bands/units.
Example rendered in O3 picker tests: Front Bumper Condition (Exterior).

## §8 Measurement preset
Shows: unit (UNIT set), numeric input, precision, allowed range, equipment,
bands (inclusive/exclusive bounds explicit per band), auto-derived result codes,
evidence + safety flags. Validation: overlap/gap/reversed/out-of-range/unknown-unit
rejected at save (C4-01); thresholds are admin data — no invented regulatory defaults.
Evaluation: existing derived-result path (`TechnicianStore.java:578-585`) reused
for preview and execution identically.

## §9 Functional preset
Shows: result options (Working/Not working/Partial/Not applicable via option set),
observations, fault-conditional evidence, safety flag. Hides: bands/units.

## §10 Checklist preset
Shows: multiple fields, each with type/option-set/required/order/instructions/
per-field evidence. No new field types (§10 brief constraint honored).

## §11 Advanced mode
**No separate Advanced preset.** Expandable "Advanced" sections inside every preset:
multi-point, tyre-age, applicability JSON, severity policy, equipment/sensors,
guide images, standard spec text. Rationale: presets already map to config subsets;
a 5th mode duplicates navigation for zero capability gain.

## §12 Creation workflow (6 steps, adaptive)
1 Basics (category, name, preset, description, instructions, guide image) ·
2 Configuration (fields/options/required/order; measurement section only if preset needs) ·
3 Results & evaluation (result options, bands, severity, applicability) ·
4 Evidence & safety (photo/video conditions, equipment, safety-critical) ·
5 Translations (tabs, generate, review status) · 6 Preview & Publish.
Simple presets collapse irrelevant steps (Visual/Functional skip 3's band block).
Draft autosave: assembled payload per step-save replaced by single-tx draft save (Q118).

## §13 Inspection Options integration
Picker per O-initiative §8: existing set (search+preview) / inline new reusable
set / field-specific (domain_key) / unit set for measurements; system-locked sets
show lock reason from capabilities DTO; shared-set usage warning before save.

## §14 Technician preview
Interactive sample-data preview reusing technician item widgets: selecting damage
shows evidence demands; entering measurement shows derived result from bands live;
localized labels follow editor language toggle. Watermarked SAMPLE; writes nothing.

## §15 Items listing
Name, category, preset/type, published version, draft badge, status, template
usage count, safety-critical flag, translation readiness, owner scope, updated.
Search/filter (category/status/safety)/sort. Row actions: view, edit draft, new
version, duplicate, preview, history, retire. Expandable detail for the rest.

## §16 Duplication
Copy: fields, bands, evidence rules, options **references** (shared sets stay shared),
instructions, safety, translations (copied as UNAPPROVED), guide-image refs.
New identity + own lifecycle; no answers/jobs/reports copied. Tenant copies never
write back to global originals (C6).

## §17 Versioning (keep exactly)
Published immutable · single draft · templates pin versions · explicit upgrade only ·
assigned/in-progress frozen · history reproducible. Single-draft restriction kept
(`PlatformContentStore.java:355-356` conflict is the correct UX with clear copy).
Version history view shows status/dates/usage; diff summaries only if C3 evidence shows demand.

## §18 Evidence & safety (keep gates, simplify presentation)
Rules stay first-class: photo/video minima, result-conditional evidence,
safety-critical mandatory evidence, notes/min-chars (relational rule rows,
`TechnicianStore.java:439-444`). Publication and completion both validate —
no gate weakened for UX. UI presents as one "Evidence & safety" step with
per-result condition builder.

## §19 Backend simplification (completes B-G4/M2-03)
Split `MasterContentService` (33tx) into: Categories, ItemVersions,
ItemConfiguration, PublicationValidation, EquipmentRefs, ReasonCodes,
GuideImages, TranslationIntegration — over existing JDBC stores. Legacy JPA
repos (LocalizedContent/Reason/Equipment/Dropdown) exit per M2-03/V169.
Tx boundaries: item+version+config writes stay single-tx per operation;
file-size guideline per CLAUDE.md (≤400 lines UI; services split by responsibility, not by line count).

## §20 One authoritative configuration model
C0-01 inventory decides per column-group (writers/readers enumerated):
relational wins for fields/bands/evidence/options (snapshot-consumed);
JSON **kept** where it's genuinely version payload (candidates: severity_policy,
applicability — decide in inventory, not assumed). Conflicts reported as data
rows for explicit resolution during C2 backfill; dual-read window time-boxed to C2 duration.

## §21 Dynamic localization for categories/items
Translations live in dynamic pipeline (L): tabs in category/item editors,
auto-generate via worker, review states, outdated-on-source-edit, publish/activation
gates (categories §5, items existing). `nameAr/labelAr` legacy fold-in retired once
single translations-map write path is authoritative (C1). Static UI strings → L1 ARB.

## §22 Seeder restriction
Bootstrap/starter only (initial GCC checklist + required refs + demo seed).
Idempotent upserts keyed by stable codes; must never overwrite admin edits,
approved translations, or published versions — C7-01 verifies upsert semantics
per table and moves starter content to structured datasets only if C0 evidence
shows lower maintenance cost (default: keep Java seeder, it's 250 lines).

## §23 Enterprise Master Library (C6)
Platform-global (NULL org) vs tenant-owned (`organisation_id` on categories/items/
templates — rides M1-04 + new cols in C6 migration). Duplicate-to-customize;
no inheritance/cascade. Suspended tenant: content frozen read-only. Deleted org:
content hard-deletes with M6-09 (historical jobs' snapshots retain labels).
Vertical starter *template packs* (used-car/fleet/rental) = published global
templates seeded as content, not code (Q121).

## §24 Subscription/white-label compatibility
Capabilities gated centrally via M3 entitlements (no per-module checks);
proposed paid differentiators (Q122): tenant custom items/templates, advanced
measurement config — **founder decides**; default: included in all paid plans.
White-label never alters ids, safety semantics, or historical records.

## §25 Complete workflow validation (brief §25, 18 steps)
Each step mapped to existing endpoint/screen in C5-01 regression pack:
category create (§4) → item create+preset (§12) → configure → translations (§21) →
preview (§14) → publish (§17) → template pin (§17) → publish template → job create →
assign → technician download (snapshot §26) → execute fields/measurements/evidence →
submit/sync → report/share → later edits don't touch history (fixture-proven).

## §26 Offline compatibility
Snapshot already carries fields, options, bands, evidence rules, guide refs
(`TechnicianStore.java:368-508` reads); C5 verifies localized labels frozen in
snapshot survive later master edits and language switches never renumber codes.

## §27 Historical integrity
Reports render from snapshot+codes; renames/retires/retranslations/threshold changes
never recalc completed inspections (existing derived results stored, `:578-585`);
reassessment is a separate authorised workflow — not built here.

## §28 Draft saving & consistency
Today: per-step saves (`item_edit_page.dart:120-124` switch) + per-section endpoints
(PlatformMasterConfigController replaces) → partial drafts possible, publish validates.
C3-03: assembled draft payload, single tx per save, optimistic version check,
interrupted-session recovery via draft version in server (not localStorage-only).
Publish always revalidates the whole assembled config.

## §29 Security & auditability
Platform writes stay PLATFORM_ADMIN (M2 sub-roles: MASTER_WRITE permission);
tenant writes org-scoped (C6) with neutral-404 isolation; published-version mutation
endpoints reject (existing requireDraft); retire guards (§18/§5); upload sniffing
for guide images (existing media inspector); audit via M2 unified writer for
create/update/publish/retire/duplicate/translate-approve events.

## §30 Roadmap C0–C8 (phases, cards, rollback)
C0 audit · C1 category fix · C2 backend consolidation (after M2-03) · C3 UI/UX
(presets/preview/duplication/draft-save) · C4 integration (options/bands/evidence) ·
C5 compatibility pack · C6 enterprise ownership · C7 legacy cleanup · C8 QA.
Rollback: C2 dual-read window (JSON retained until C7); UI phases revert per-app
(goldens are the evidence); C6 columns nullable until enforce.

## §31 Testing (§29 brief matrix)
Category draft/activation/retire-in-use · preset creation ×4 (goldens at each step) ·
band boundary matrix (overlap/gap/precision) · evidence gates (missing photo blocks
complete) · translation generate→review→publish · duplication independence ·
immutability (publish v2 → v1 job report byte-identical) · template pinning ·
offline execution+sync · concurrent edit (two admins, one draft → conflict copy) ·
interrupted authoring (kill mid-save → draft intact) · tenant isolation · ar-RTL goldens.

## §32 Principles, deliverables, sequencing
Principles as brief §30 (simple things simple, advanced available, immutable
published, offline-first, one authority per responsibility, reuse over rewrite).
Deliverables §31 of brief map: assessment §2 · lifecycle diagram §8/§25 · defects §2/§5 ·
business value §1 · target §3–§6 · KEEP/REMOVE matrix (v2 §4, retained) · UX §4/§6/§14/§15 ·
presets §5–§11 · backend plan §19 · data model §20 · versioning §17 · history §27 ·
localization §21 · options §13 · offline §26 · enterprise §23 · migration §20/§30 ·
roadmap §30 · testing §31 · risks/rollback §30.
**Sequencing vs plan:** C0/C1 immediate (small, unlock authoring); C2 after M2-03;
C3 with M4/L2 (preview shares widgets); C4 with O3; C6 with M1-04/O5-01; C7 after C5 soak.

Cards (PROPOSED in PROGRESS.md): C0-01, C1-01, C2-01, C3-01, C3-02, C3-03, C4-01, C5-01, C6-01, C7-01, C8-01.
Open decisions: Q117 (category fix shape), Q118 (assembled save), Q119 (preset scope),
Q120 (JSON survivors), Q121 (vertical starter packs), Q122 (paid differentiators).

## UPDATE 2026-12-11 (founder expanded brief — dynamic measurement engine, disciplines, evidence/report gaps)

Extends §§5–8, §20, §24 above; card IDs unchanged, scopes widened as noted.

- **Dynamic Measurement Engine (C4-01 expanded):** multiple independent numeric
  fields per item; band matching keyed by **field identity + unit** (today bands are
  per item-version, `TechnicianStore.java:449` — field-scoping bands is C4 work);
  positive/negative values per field constraints; decimal precision enforced
  client+server; explicit inclusive/exclusive bounds; overlap/gap/reversed-range
  validation at save; results stored per measurement (`band_id, derived_result_code`,
  `:647-655`) with **no aggregation engine** — technician-selected overall result stands.
- **Measurement points (C3-02/C4-01):** labels are configuration, not code —
  FL/FR/RL/RR, Front/Rear, Left/Right, Before/After, Inside/Middle/Outside, custom
  names all via existing value-index/multi-point machinery (`value_index` in
  measurement rows `:578`; multi-point toggle in create/edit). Before/after =
  separate fields or indexed points; delta calculations deferred.
- **Units (O-initiative):** extend UNIT catalogue via Inspection Options (degrees,
  volts, amps, CCA, %, mm, µm, PSI, bar, °C, RPM, distance, speed) — backend-defined
  semantics stay locked; new units enter through the taxonomy seed path, not free text.
- **Disciplines as starter content (C6-01, same engine, no new modules):**
  Battery Health (voltage/rated+measured CCA/SoH/SoC/terminals/tester evidence),
  Electrical (DTC multi-entry, alternator volts, charging/starter), Tyre & Wheel
  (tread, pressure, age, sidewall, camber/caster/toe, per-wheel + before/after,
  alignment report attachments), Pre-Drive (odometer start, fuel, fluids, warnings),
  Road Test (acceleration, shifting, steering, braking, noise/vibration, distance/duration),
  Post-Drive (odometer end, leak rechecks, warnings). Thresholds = approved standards
  configured as bands — never invented defaults.
- **Evidence corrections (supersedes v1/v2 preset wording):** evidence rules are
  **per item-version + result_code** (`TechnicianStore.java:437-441`) — per-**field**
  evidence is **not supported today**; Checklist preset must not promise it (future
  enhancement only, Q126). DOCUMENT attachments exist for evidence but are
  **excluded from customer reports** (clean publication filters PHOTO/VIDEO only,
  `CleanEvidencePublicationService.java:46,65,76`) while workshop review can fetch
  them — fix belongs to Reports initiative (C5-01 regression + Reports card):
  customer visibility per explicit sharing flag, workshop access preserved.
  Road-test items must never require device handling while driving (evidence rules
  for road-test items restricted to parked-state captures — validate in C4-01).
- **Template stages (dependency recorded for Templates redesign):** sequential
  stages (Pre-Drive → Road Test → Post-Drive) via ordered categories first;
  mandatory progression + blocked/unsafe-road-test exceptions with recorded
  reasons are a Templates-initiative design input (C6-01 dependency note), no
  generic workflow engine.
- **Equipment (scope boundary):** manual entry only in this initiative —
  equipment catalogue = reference data (tools/testers named on items), **not**
  device integrations. Bluetooth/OBD/battery-tester/alignment-machine integrations
  deferred until enterprise requirement exists (Q127).
- **Card scope updates:** C3-02 gains preset field/band defaults per §5–§10 of brief;
  C4-01 gains field-scoped bands + precision/bounds validation + road-test evidence
  restriction; C5-01 gains DOCUMENT-visibility + measurement-history fixtures;
  C6-01 gains discipline starter packs (Q121/Q124 already open).

## Append 2026-12-16 (founder decision): automatic identifier generation

Applies to this initiative's entities: technical code/id/slug/version inputs are removed from forms
and generated server-side (see 00-decisions.md inventory). Rename/translation never regenerates ids;
existing codes preserved; clone/duplicate mints new ids for new entities only.
