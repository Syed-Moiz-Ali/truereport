# C0-01 - Audit sign-off for the Categories & Items initiative

- Card: C0-01 (initiative C0-C8), spec `docs/enterprise-plan/categories-items-redesign.md`
- Branch: `feat/c0-01-categories-audit`, off `main@66f874f6` (C1-C8 merged)
- Date: 2026-12-20
- Scope: verification only. No product code, no schema, no endpoint changed.
- Method: read the whole redesign doc, extracted every verifiable claim (the §2
  "verified" baseline, the file:line statements in §§5-29, the 2026-12-11
  UPDATE, and the target-design claims C1-C8 could have delivered), then
  re-checked each against the current tree with grep/read. Founder decisions
  and business-intent statements are NOT VERIFIABLE (they need founder input)
  and are never guessed. Verdicts: **CONFIRMED** (claim holds; current
  file:line given), **CORRECTED** (stale or wrong - the actual state, the
  current file:line and the card that changed it are given), **NOT
  VERIFIABLE** (no repo evidence exists to check it).

## 1. Source availability

- All 32 sections of the doc exist (`categories-items-redesign.md:9-233`),
  plus the 2026-12-11 UPDATE (`:235-284`) and the 2026-12-16 Append (present
  in the working tree, uncommitted at audit time). No claim is dropped for a
  missing section.
- The founder brief (32 sections) is **not in this repo**, so claims that
  exist only as "brief §NN" references are NOT VERIFIABLE: §25
  (`:174-179`), §31's matrix source (`:212-218`) and §32's deliverables
  (`:220-227`). Where the doc restates the brief, the restatement is checked
  instead.
- §32 (`:224`) references a "KEEP/REMOVE matrix (v2 §4, retained)". The v2
  document is not in the repo or its history (only this v3 file exists), so
  that deliverable is NOT VERIFIABLE.

## 2. §2 baseline claims ("Existing implementation (verified)")

The §2 bullets are the doc's own "verified" statements; each is re-checked
post C1-C8.

| # | Claim (doc lines) | Verdict | Evidence (current repo) | Impact on remaining C items |
|---|---|---|---|---|
| B1 | Categories flat, status-only lifecycle, no versioning, live-row update, `requireOverlaysApproved`, retire-in-use, legacy `*Ar` fold (`:15-19`) | **CORRECTED** | C1-01 added `platform_category_versions` (`V190__platform_category_versions.sql:9-30`) and rewired edits to it: update writes the single draft (`MasterContentService.java:188-221`), activation gates on overlay issues (`:291-311`), discard (`:313-320`), retire still blocks on items (`:339-351`). The parent table CHECK still allows ACTIVE/RETIRED only (`V101__platform_clean_content.sql:19`) while revisions carry DRAFT/ACTIVE/RETIRED (`V190__platform_category_versions.sql:23-24`); `MasterContentService.java:167` is now only the create-status selection. `requireOverlaysApproved` no longer exists - the gate is `translationGate.overlayIssues` (`MasterContentService.java:296-306`). `mergeLegacy` is still used (`:174-176`, `:517`). Categories are still flat (no parent column, `V101__platform_clean_content.sql:5-20`). | "No versioning" is obsolete: remaining C work must treat categories as versioned. The parent-row DRAFT mismatch (`MasterContentService.java:181` vs `V101__platform_clean_content.sql:19`) is a C1 follow-up risk, not exercised by this card. |
| B2 | Items versioned, single draft, config split-brain JSON vs relational (`:20-27`) | **CORRECTED** | Single draft kept: `PlatformContentStore.java:636-639` (`DRAFT_EXISTS`) and `:835-845` (`requireDraft`); the old `:355-356`/`:488-493` now point at category-revision and summary code. C2-01/C7-01 changed the config model: the three list JSON columns are gone (`V195__drop_mirrored_item_config_json.sql:1-10`) and relational tables are the authority (`ItemConfigRepository.java:105-176`); only `severity_policy_json`, `applicability_json`, `note_requirement`, `evidence_requirement`, `min_photos` remain on the version row (`PlatformContentStore.java:607-608`, `:750-752`). Relational config is consumed at pin (`JobSnapshotPinService.java:284-294`) and checklist read (`TechnicianStore.java:591-619`). | Q120 is settled; only the multi-point label schema delta and similar remain. |
| B3 | 6-step wizard, URL steps, per-step saves (`:28-29`) | **CORRECTED** | Still 6 steps (`item_edit_page.dart:27-33`) with URL step routing (`:113-121`), but saves are assembled, not per-section: all five editable steps go through one call with `expectedVersion` (`:138-159`, `:161-207`, calls `:875`, `:913`, `:935`, `:953`, `:971`; server `PlatformItemService.java:220-273`). The cited `:120-124` is now the step-router catch block. | §28/Q118 is delivered; no draft-save work remains. |
| B4 | Capabilities present: multi-point, tyre age, guide images, equipment refs, safety flag+listing, no technician preview (`:30-33`) | **CORRECTED** (partly) | Multi-point/tyre age exist in the create payload (`item_create_page.dart:205-206`), the advanced card (`item_create_advanced_card.dart:93-147`) and the edit metadata section (`item_edit_page.dart:1203-1288`, toggle `:1496-1498`). Safety flag renders in the listing (`master_library_screen.dart:787`, `:991`). Guide image/equipment are server capabilities (`MasterContentService.java:759-812`) but the client create sends them empty (`item_create_page.dart:200-201`) and the metadata save sends `guideImageId: ''` (`item_edit_page.dart:1291`), which the server normalises to NULL (`PlatformContentStore.java:781`) - a metadata save clears an existing guide image and no authoring UI exists. No technician preview exists (no preview feature under `client/apps/platform_admin_app/lib/src/features/master_library`; the "preview card" is a config summary, `item_create_page.dart:471-494`). | §14 remains unbuilt. The guide-image clear-on-save is a follow-up defect for the C1 area. |
| B5 | Seeder: idempotent GCC 6-cat/30-item bootstrap (`:34`) | **CORRECTED** | Still idempotent: 6 categories (`DefaultChecklistSeeder.java:541-552`), 30 items (`:554-677`), insert-only by code check (`:132-137`, `:234-238`), template `:460-474`; header `:26-29`. The old `:229-231` no longer brackets the bootstrap. The file is 864 lines, not the 250 §22 assumes, and now writes relational config (`:226-230`). | §22's "250 lines" default-keep argument is stale. |
| B6 | B-G4/M2-03 hybrid: legacy JPA reasons/equipment/dropdowns/localized + `ItemConfigRepository` (`:35-36`) | **CORRECTED** | Reasons/equipment/dropdowns are now `platform_*` repositories (`MasterContentService.java:74-77`), not legacy JPA; `LocalizedContentRepository` is still legacy (`:73`, write path `:907-915`); `ItemConfigRepository` is at `:80`, not `:69-76`. C2-01 delivered config authority, not the §19 service split (see T7). | The M2-03 overlap is mostly closed; `localized_content` is the one remaining hybrid. |

## 3. Line-cited claims in §§5-29

| # | Claim (doc lines) | Verdict | Evidence (current repo) | Impact |
|---|---|---|---|---|
| L1 | §5 gate semantics preserved: activation still requires approved overlays (`:54`) | **CORRECTED** (citation; semantics confirmed) | Semantics hold via `translationGate.overlayIssues` (`MasterContentService.java:296-306`), which returns the structured 409. The cited `:171-174` is now inside `createCategory`. Changed by C1-01 (and the L3-02 coverage gate it reuses). | No scope change. |
| L2 | §8 derived-result path `TechnicianStore.java:578-585` reused for preview and execution identically (`:71-72`) | **CORRECTED** | `TechnicianStore.java:575-589` is now `scoreBands`. The band path is `TechnicianInspectionService.java:1868` and `bandFor` `:2184-2195`. No technician preview exists at all (T3). | Preview work, if still wanted, must be a new card. |
| L3 | §17 single-draft restriction kept (`:122`) | **CONFIRMED** (substance; citation moved) | `PlatformContentStore.java:636-639` (second draft 409), `:835-845` (published immutable); pin verified `JobSnapshotPinService.java:155-164`. | None. |
| L4 | §18 notes/min-chars as relational rule rows, `TechnicianStore.java:439-444` (`:128-129`) | **CORRECTED** | Evidence rules read `TechnicianStore.java:591-601`; enforced `TechnicianInspectionService.java:2153-2160`. | None. |
| L5 | §26 snapshot already carries fields/options/bands/evidence/guide refs (`TechnicianStore.java:368-508` reads) (`:181-184`) | **CORRECTED** | The pin is built by `JobSnapshotPinService.java:272-282` with config `:284-294`; the checklist read is `TechnicianStore.java:426-463`. The cited `:368-508` now spans notifications, template stages and item reads. | None - offline work is C5-proven. |
| L6 | §27 derived results stored, `:578-585` (`:186-189`) | **CORRECTED** | Stored measurement rows are read at `TechnicianStore.java:731-742` and written at `:801-811`; the cited range is `scoreBands`. | None. |
| L7 | §7 "Example rendered in O3 picker tests: Front Bumper Condition (Exterior)" (`:64`) | **CORRECTED** | No such fixture exists: repo-wide grep for "Front Bumper" under `client/` returns 0 hits; O3 picker tests live in `item_field_option_picker_test.dart` without that data. | None - illustrative only. |

## 4. UPDATE 2026-12-11 claims

| # | Claim (doc lines) | Verdict | Evidence (current repo) | Impact |
|---|---|---|---|---|
| U1 | Bands are per item-version (`TechnicianStore.java:449`); field-scoping is C4 work (`:240-243`) | **CORRECTED** | Bands are read `TechnicianStore.java:603-619`; `:449` is now `note_requirement`. Matching already keys on field code (`TechnicianInspectionService.java:2184-2195`) but ignores unit/direction. C4-01 delivered field-role metadata (`V192__issue_field_role_metadata.sql`), not field-scoped band matching. | Still open if field+unit matching is wanted. |
| U2 | Results stored per measurement (`band_id`, `derived_result_code`, `:647-655`); no aggregation engine, technician result stands (`:244-245`) | **CORRECTED** | Storage read `TechnicianStore.java:731-742`, write `:801-811`. An aggregation/suggestion exists: worst band across fields (`TechnicianInspectionService.java:1859-1893`), and a technician result that disagrees is a validation error (`:1889-1892`). | The technician still selects the result, but it is not purely advisory - document that. |
| U3 | Measurement-point labels are configuration, all via existing value-index/multi-point machinery (`:246-250`) | **CORRECTED** | Point labels are hardcoded FL/FR/RL/RR (`TechnicianInspectionService.java:1629`); only persisted `value_index` values extend the list (`:1624-1638`). `multi_point` is a boolean (`V101__platform_clean_content.sql:52`) with no labels column/table anywhere. C8-READINESS names `platform_item_metadata` as the delta target, but that table was dropped (`V103__platform_clean_content_constraints.sql:75`) - the delta belongs on `platform_item_versions` (or a child table). | The main remaining C schema item (C3-02 residual). |
| U4 | `value_index` in measurement rows `:578` (`:248-249`) | **CORRECTED** | `TechnicianStore.java:733` (read), `:806` (write). | None. |
| U5 | Evidence rules are per item-version + result_code (`TechnicianStore.java:437-441`); per-field evidence unsupported (`:262-264`) | **CONFIRMED** (substance; citation moved) | `TechnicianStore.java:591-601`; `platform_evidence_rules` has no field column. Q126 stays future-only. | Checklist preset must not promise per-field evidence. |
| U6 | DOCUMENT evidence excluded from customer reports (`CleanEvidencePublicationService.java:46,65,76`) (`:264-269`) | **CORRECTED** | R2-01 now selects DOCUMENT (`CleanEvidencePublicationService.java:52`) and handles it explicitly (`:60-62`); it still gets no public derivative (`:75-99`). R2-02 added `customer_visible` default FALSE (`V200__evidence_customer_visibility.sql:8-9`) and the public reader serves only shared documents (`CleanPublicReportReader.java:153-170`). | The Reports-initiative half is delivered; no C work remains. |
| U7 | Road-test items restricted to parked-state evidence, validated in C4-01 (`:270-271`) | **CORRECTED** (not delivered) | C4-01 delivered field-role metadata. No parked-state evidence rule exists (grep "parked": 0 hits in `server/src` and `client`). TPL4-02 later added stage prerequisites/blocked reasons (`V199__stage_prerequisites.sql`), a different mechanism. | Still open; needs an owner. |
| U8 | Template stages are a dependency for the Templates redesign (`:272-276`) | **CONFIRMED** | Stages delivered by TPL4-01 (`V198__template_stages.sql`) and TPL4-02 (`V199__stage_prerequisites.sql`); grouping `job_stage_view.dart:44-52`, `stage_block_rules.dart:136-137`. | Closed. |
| U9 | Equipment is reference data only, no device integrations; Q127 open (`:277-280`) | **CONFIRMED** (repo) / decision open | Equipment stays catalogue data (`MasterContentService.java:75`); no device-integration code exists. Q127 is founder input -> NOT VERIFIABLE. | None. |

## 5. Target-design claims re-checked after C1-C8

| # | Target claim (doc lines) | Verdict | Evidence (current repo) | Impact |
|---|---|---|---|---|
| T1 | §4 categories module: inline create/edit, reorder, search, usage drill, safe retire (`:41-45`) | **CORRECTED** | Create/edit/activate/retire exist (`categories_screen.dart:60-160`, `:319`, `:354`), reorder exists server-side (`MasterContentService.java:368-380`) and in the client API (`platform_config_api.dart:306`, `platform_providers.dart:377`) but is not wired in the UI; the screen has no search field and no usage drill (`GovernanceService.impact` `:86` has no category UI caller). | Partial; the §4 list/search/usage parts remain. |
| T2 | §12 adaptive 6-step creation (`:88-95`) | **CORRECTED** | The edit page always shows the fixed 6 steps (`item_edit_page.dart:27-33`, no preset filtering); create is one form with a preset chooser (`item_create_page.dart:106-110`). No step collapse exists. | Preset-driven step hiding remains. |
| T3 | §14 technician preview (`:102-105`) | **CORRECTED** (not implemented) | No preview feature exists in the master-library feature (grep 0); `item_create_page.dart:471-494` is a configuration summary, not an interactive technician preview. | Remains. |
| T4 | §15 items listing: usage count, preview, history actions (`:107-111`) | **CORRECTED** | Name/category/version/status/safety/owner render (`master_library_screen.dart:629`, `:772`, `:974`, `:991`; `platform_config_models.dart:215-272`). Template usage count, preview and history are absent from the model and screen (grep 0). | Partial. |
| T5 | §16 duplication copies independent rows, shared option-set references stay shared (`:113-117`) | **CONFIRMED** | `PlatformItemService.java:150` audit, `PlatformContentStore.java:669` duplicate, `ItemConfigRepository.java:259-273` child copy; C8 row 6 (`C8-READINESS.md:29`). | None. |
| T6 | §17 versioning kept exactly (`:119-123`) | **CONFIRMED** | See L3; pin and immutability proven by C8 row 8 (`C8-READINESS.md:31`). | None. |
| T7 | §19 split `MasterContentService` into 8 services (`:132-138`) | **CORRECTED** (not delivered) | `MasterContentService.java` still exists (960 lines, 49 `@Transactional`) plus `PlatformItemService.java` (12); no Categories/ItemVersions/PublicationValidation/EquipmentRefs/ReasonCodes/GuideImages/TranslationIntegration service exists in `server/src/main/java/com/truereport/masterdata`. C2-01 instead delivered config authority. | A new card is required if the split is still wanted. |
| T8 | §20 one authoritative config model; C0-01 inventory decides column groups; dual-read time-boxed to C2 (`:140-145`) | **CORRECTED** | No C0-01 inventory existed before this audit; C2-01's completion report carries it (`docs/enterprise-plan/PROGRESS.md:253`). Outcome: 3 mirrored columns dropped in C7 (`V195__drop_mirrored_item_config_json.sql:1-10`), `severity_policy_json` + `applicability_json` kept. The dual-read window lasted C2 -> C7, not "C2 duration". | Settled (Q120). |
| T9 | §21 dynamic localization; legacy `nameAr/labelAr` fold-in retired once the translations map is authoritative (`:147-151`) | **CORRECTED** | Inline tabs and source-hash staleness are delivered (`PlatformContentStore.java:785-786`; L3-01), but the legacy fold-in is NOT retired: `MasterContentService.java:174`, `:517`; DTO fields `CategoryRequest.java:12`, `:17-18`. | Retirement still pending. |
| T10 | §22 seeder restriction; move to structured datasets only if C0 evidence says so (`:153-158`) | **CORRECTED** | C7-01 did not move starter content; the Java seeder is kept and is 864 lines (see B5). | Stale size argument only. |
| T11 | §23 enterprise library: `organisation_id` on categories/items/templates; suspended tenant frozen; deleted org hard-deletes with M6-09 (`:160-166`) | **CORRECTED** | Categories/items got `organisation_id` in `V194__master_content_organisation_ownership.sql:18-28`; templates were deliberately left unchanged there (`:10-13`) and only got ownership later in TPL2-01 (`V196__template_organisation_ownership.sql`). Suspended-tenant read-only is NOT implemented in masterdata (no `isSuspended` caller in the module; central gates are job create/publish, `WorkshopJobAdminService.java:1401`). M6-09 is a soft delete + anonymisation, never a hard delete (`OrgDataDeletionService.java:26-46`) - so "content hard-deletes with M6-09" is false. | Suspension freeze contradicts §24 (see T12); needs a founder decision. |
| T12 | §24 subscription/white-label: gated centrally, no per-module checks; white-label never alters ids/safety/history (`:168-172`) | **CORRECTED** | `EntitlementService` exists (`EntitlementService.java:118`), and C5-01 pins that master-data authoring stays available in every subscription state (`CompatibilityRegressionTest.java:62`, `:211-221`) - the opposite of §23's freeze claim in the same document. White-label preservation is CONFIRMED (`CompatibilityRegressionTest.java:224-226`). Q122 is open. | Founder must resolve the §23/§24 contradiction; Q122 still open. |
| T13 | §25 18-step workflow mapped to endpoints/screens in the C5-01 pack (`:174-179`) | **NOT VERIFIABLE** | No §25 mapping document exists; C5-01 delivered the §24/§26 rows only (`docs/enterprise-plan/PROGRESS.md:263`); staging E2E is unproven until M6-03 (`C8-READINESS.md:95-96`). |
| T14 | §26 localized labels frozen in the snapshot survive later master edits and language switches (`:181-184`) | **CORRECTED** | The pin freezes codes/options/bands/evidence/fields/stages/translations (`JobSnapshotPinService.java:272-294`), but only en/ar labels are frozen; es/fr resolve live (`docs/enterprise-plan/PROGRESS.md:263`, C5-01 limitation). | The C5 residual stands. |
| T15 | §27 historical integrity: stored derived results never recalculated (`:186-189`) | **CONFIRMED** | Immutable pin + stored measurement results (L6); C8 row 7 byte-identical report test (`C8-READINESS.md:30`). | None. |
| T16 | §28 assembled draft payload, single tx, optimistic check, publish revalidates (`:191-196`) | **CONFIRMED** | `PlatformItemService.java:220-273` (`requireVersion` `:227-230`, `PlatformContentStore.java:852-863`); client `item_edit_page.dart:161-207`. | None. |
| T17 | §29 security/auditability incl. guide-image upload sniffing (`:198-203`) | **CORRECTED** (one part) | Platform sub-role gate `MasterContentController.java:28`; tenant neutral 404 `MasterContentOwnership.java:50-57`; published mutation rejected `PlatformContentStore.java:835-845`; unified audit `MasterContentService.java:939-943`, `PlatformItemService.java:99`. Guide images validate only the declared MIME (`MasterContentService.java:775-776`); the magic-byte inspector serves evidence/brand assets (`EvidenceContentInspector.java:11-18`, `TechnicianInspectionService.java:1239-1245`). | Guide-image sniffing remains (or the doc wording must change). |
| T18 | §30 roadmap/cards (`:205-210`) | **CORRECTED** | All C cards C1-C8 have session-log entries (`docs/enterprise-plan/PROGRESS.md:244-268`), but the C card list is not in PROGRESS's Cards table (grep C0-01: only the session log and the doc itself). Per-card rollback statements were not exercised here. | Bookkeeping only. |
| T19 | §31 testing matrix (`:212-218`) | **CONFIRMED** | C8-01 mapped all 13 rows: 7 covered, 5 added, 1 blocked, 0 failed (`C8-READINESS.md:22-49`). | Row 10 (conflict copy) remains a product decision. |
| T20 | §32 principles/sequencing (`:220-233`) | **NOT VERIFIABLE** | Planning intent; the brief is absent and the Q decisions are founder input. Q states are listed in §6. |

Tally: 42 re-verified claims - **10 CONFIRMED, 30 CORRECTED, 2 NOT VERIFIABLE** (B1-B6, L1-L7, U1-U9, T1-T20). The two NOT VERIFIABLE rows are plan/brief claims, not code. Founder decisions are counted separately in §6.

## 6. Founder decisions Q117-Q124

| Decision | Doc section | State (evidence) |
|---|---|---|
| Q117 category fix shape | `:232` | Default implemented by C1-01 (draft revision + gated activation); founder has not signed it explicitly (`C8-READINESS.md:106`). |
| Q118 assembled save | `:232` | Implemented by C3-03 (`C8-READINESS.md:107`; `PlatformItemService.java:220-273`). |
| Q119 preset scope | `:232` | **Open**; the doc default (all 4 presets) is implemented (`C8-READINESS.md:108`). |
| Q120 JSON survivors | `:232` | Settled by C7-01: 3 mirrored columns dropped, `severity_policy_json` + `applicability_json` kept (`V195__drop_mirrored_item_config_json.sql:1-10`; `C8-READINESS.md:109`). |
| Q121 vertical starter packs | `:233` | **Open** (`C8-READINESS.md:110`). |
| Q122 paid differentiators | `:233` | **Open**; no entitlement check exists inside this module (`C8-READINESS.md:111`; T12). |
| Q123 | not referenced | The C plan text never references Q123 (full-doc grep: absent; `C8-READINESS.md:112`). Nothing to decide here. |
| Q124 discipline starter packs | UPDATE `:284` | **Open**, tracked with Q121 (`C8-READINESS.md:113`). |

## 7. Cross-initiative overlaps recorded in the doc

| Shared surface | Where recorded | Current status |
|---|---|---|
| Inspection Options (O) | §13 `:97-100`, §32 `:229` | O3-01 item-editor picker (`item_field_option_picker_sheet.dart`), O5-01 tenant ownership (`V193__option_set_tenant_ownership.sql:1`), O6-01 guard (`TenantOwnedOptionSetGuardTest.java`). Residuals O2-02/O3-02 (dependency endpoint, field-scoped orphans, global code uniqueness) stay listed in `C8-READINESS.md:75-85`. |
| Localization (L) | §21 `:147-151`, §32 `:229` | L3-01 inline translation tabs; L5-01 legacy UI-message removal; L6-READINESS matrix. Legacy `*Ar` fold-in still present (T9). |
| Technician execution (T) | §14 `:102-105`, §26 `:181-184` | T-08 board redesign; T-10 stage display done (`job_stage_view.dart:44-52`, `stage_block_rules.dart:136-137`); multi-point point labels still blocked (U3). |
| Templates (T) | UPDATE `:272-276` | TPL2-01 org template scope (`V196__template_organisation_ownership.sql`), TPL4-01 stages (`V198__template_stages.sql`), TPL4-02 prerequisites (`V199__stage_prerequisites.sql`); T-10 groups the served stages. |
| Reports/evidence (R) | UPDATE `:264-269` | R2-01 document publication path (`CleanEvidencePublicationService.java:52-62`); R2-02 sharing flag + signed public links (`V200__evidence_customer_visibility.sql:8-9`, `CleanPublicReportReader.java:153-170`). |
| Measurement/units (O + C) | UPDATE `:251-253` | Units are served taxonomy only (`item_bands_section.dart:155-160`, `:310`); new units enter by seed, not free text. Field+unit+precision validation is C3-02/C4-01 (`ConfigValidators.validateMeasurementBands`). |

## 8. Impact summary on the remaining C items

1. **Multi-point labels (C3-02 residual):** still blocked. Correct the delta target:
   `platform_item_metadata` no longer exists; `multi_point` is a boolean on
   `platform_item_versions` (`V101__platform_clean_content.sql:52`) and the
   point list is hardcoded (`TechnicianInspectionService.java:1629`). An
   editable-label column/child table must be added on the version (or a child
   table) plus DTO and technician-sheet reads.
2. **Q118-Q124:** Q118 and Q120 are delivered; Q117 is implemented but
   unsigned; Q119, Q121, Q122, Q124 are open; Q123 is not part of this
   initiative. See §6.
3. **§19 service split:** not delivered - needs a new card if still wanted
   (T7).
4. **§14 technician preview:** not delivered (T3).
5. **§23 vs §24 contradiction:** "suspended tenant frozen read-only" vs
   "no per-module check" - C5-01 currently pins the latter
   (`CompatibilityRegressionTest.java:211-221`). Founder decision needed.
6. **Legacy `*Ar` fold-in retirement:** still pending (T9).
7. **Guide-image client gap:** no authoring UI and a metadata save clears it
   (B4) - record for the C1 area follow-up.
8. **Road-test parked-state evidence restriction:** still unowned (U7).

## 9. Verification

- `npm run gate` - PASS 0 (run on this branch before the commit).
- Every `file:line` reference in this document was re-resolved against the
  working tree after writing: the path exists and the line (or both range
  bounds) is within the file. No reference points at a missing file or an
  out-of-range line.
- No product code changed: only this document and one PROGRESS.md session-log
  line.
