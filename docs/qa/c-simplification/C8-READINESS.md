# C8-01 readiness - full-matrix QA for Categories & Items (§31)

Status: C8-01 DONE (2026-12-19), branch `feat/c8-01-categories-qa`
(off `main@ab12115b`), unmerged.

This is the readiness record for the §31 testing matrix of
`docs/enterprise-plan/categories-items-redesign.md` and the C8 row of the
§30 roadmap. It is a verification card: each matrix row is mapped to an
existing test, or a missing test was added, or the row is recorded as
blocked. No product feature was rebuilt and no migration was written.

M6-11 boundary: the pen-test readiness pack is card **M6-11**
(`docs/qa/m6-11/PEN-TEST-READINESS.md`), not this card. C8-01 runs the
regression matrix and records readiness only; tenant-isolation evidence
here feeds the pen-test pack.

## 1. Matrix (§31 row → evidence)

Paths are repo-relative; `:NN` is the line of the test declaration
(methods without `@Test` shown by their first line).

| # | §31 row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 1 | Category draft/activation/retire-in-use | `server/src/test/java/com/truereport/masterdata/CategoryDraftRevisionTest.java:216` (edit writes the draft, ACTIVE row untouched), `:242` (discard removes draft + overlays), `:269` (blocked activation keeps the draft, structured 409 per lang/state), `:307` (reviewed overlays promote), `:343` (retire allowed for an unused draft), `:360` (workshop admin cannot edit revisions); retire-in-use `MasterContentCoverageTest.java:203` (409 `CATEGORY_IN_USE`), `:208` (retire draft then item creation 409 `CATEGORY_RETIRED` at `:230`); client `client/apps/platform_admin_app/test/checklist/checklist_test.dart:465` (draft revision pre-fills the editor and activates from the row), `:521` (categories list/add/edit/retire call the expected APIs) | COVERED |
| 2 | Preset creation ×4 (goldens at each step) | Functional all 4 presets `client/apps/platform_admin_app/test/checklist/item_create_test.dart:491` (preset visibility matrix - measurement in content, others in Advanced), `:543` (each preset emits a server-valid payload: evidence/notes/minPhotos/multiPoint/result options); goldens `item_create_shots_test.dart:112` (measurement 1440), `:128` (visual 390 RTL), **added** `:143` (functional 1440); checklist (the default preset) is the baseline shot set `:21` (390), `:33` (390 RTL), `:59` (768), `:71` (1024), `:83` (1440) | ADDED - functional preset had no golden; 4/4 presets now captured |
| 3 | Band boundary matrix (overlap/gap/precision) | Client rules `measurement_band_rules_test.dart:61` (contiguous bounds are clean - touching boundary is not an overlap), `:66` (overlap error), `:72` (gap warning only), `:80` (reversed/zero-width error), `:87` (different units or directions never overlap-check), `:102` (bound above a field decimalPlaces), **added** `:112` (bound exactly at decimalPlaces is allowed), `:120` (DB scale caps decimals), `:128` (unconfigured precision enforces only the DB scale); widget `item_edit_test.dart:1552` (gap warns but saves), `:1579` (overlap + precision block the save), `:1606` (equal bounds and excess precision rejected in the sheet); server `MasterdataConfigCoverageTest.java:260` (`:290` overlap 422, `:295` reversed range 422, `:304` contiguous 0-3 / 3-9 accepted) | ADDED - one exact-limit precision case; overlap/gap/reversed were already covered on both sides |
| 4 | Evidence gates (missing photo blocks complete) | Client gate `client/apps/technician_app/test/inspection/item_assessment_controller_test.dart:111` (evidence minimums gate save until satisfied), `item_sheet_test.dart:1445` (1 of 3 required + "At least 1 more photo is required" in hint and footer), `:1982` (document requirement blocks save until added), golden `item_sheet_shots_test.dart:460` (`item_evidence_required`); server `EvidenceRuleMinimumsTest.java:272` - `:358` missing required video -> 422 with a videos issue, **extended** `:371` missing required photo -> 422 with a photos issue, then the added photo satisfies it; publish gate `MasterdataConfigCoverageTest.java:418` (safety-critical evidence rules required before publish) | ADDED - the server photo branch had no direct test (only the client gate); video branch was already covered |
| 5 | Translation generate→review→publish | Client `client/apps/platform_admin_app/test/localization/inline_translation_tabs_test.dart:261` (source + every bundled language), `:312` (pending/reviewed badges), `:371` (save writes through the content API), `:397` (review actions only for pending/stale), `:432` (Arabic input RTL); category revision gate `CategoryDraftRevisionTest.java:269` (activation blocked with per-lang issue + nextAction), `:307` (approved overlays promote); item publish gate `MasterdataConfigCoverageTest.java:393` (safety gate first, then translation blockers) and `:441` (reviewed es/fr/ar overlays let the item publish); aggregation `TranslationPublishAggregationTest.java:115` (create-time rows PENDING_REVIEW, aggregated 409, publish) | COVERED |
| 6 | Duplication independence | Server `ItemDuplicationTest.java:147` (version payload and every child row re-inserted as independent rows - translations, issue fields, bands, evidence rules, list payloads; `:237-244` source and copy band ids disjoint); client `item_edit_test.dart:928` (overflow duplicate opens the copied draft), `checklist_test.dart:388` (row duplicate opens the new draft) | COVERED |
| 7 | Immutability (publish v2 → v1 job report byte-identical) | **added** `server/src/test/java/com/truereport/compat/CategoryItemMatrixQaTest.java:66` - a v1-pinned job gets a stored report version; the item is edited into a draft and published as v2 through the real `MasterContentService`; the test asserts the live item moved to v2 and the template still serves v1 (non-tautology), while the checklist snapshot JSON, its hash, the served report content/hash and the stored report version stay byte-equal. Cross-refs `OptionSnapshotRegressionTest.java:254` (legacy report byte-identical after master edit), `:283` (platform report byte-identical), `CompatibilityRegressionTest.java:237` (pin frozen against label/translation edits) | ADDED |
| 8 | Template pinning | `server/src/test/java/com/truereport/templates/UnifiedTemplateWorkflowIntegrationTest.java:113` - `:271-295` a job created on workshop v2 keeps its pinned checklist snapshot after live template rows are mutated (hash unchanged, sort order still the pin); v1 becomes RETIRED when v2 publishes `:255-264`; `CompatibilityRegressionTest.java:237` (pin ignores later master edits and language switches); `JobSecurityIntegrationTest.java:337` (retired master items block new jobs, pinned work untouched); `OptionSnapshotRegressionTest.java:114` (pin wins over rename/translation change) | COVERED |
| 9 | Offline execution+sync | Technician `client/apps/technician_app/test/sync/sync_service_drain_test.dart:264` (clean drain - assessments first, evidence once), `:298` (forced conflict kept with both payloads, use-server drains), `:339` (interrupt after upload - retry resumes without duplicating evidence); `offline/offline_job_replay_test.dart:375` (dependents held until create succeeds), `:412` (rejected-but-retained replay syncs after reactivation); `offline/compatibility_regression_test.dart:212` (snapshot round-trip keeps every code + frozen labels), `:249` (Drift cache serves it verbatim, branch-scoped); `sync/conflict_preservation_test.dart:160` (retry never deletes an unresolved conflict), `:177` (resolution audit trail); `offline/offline_scope_test.dart:100` (another branch never sees the first queue), `:295` (drains only the active scope); `offline/storage_lifecycle_test.dart:154` (queued work pins evidence), `:225` (eviction keeps the report snapshot) | COVERED |
| 10 | Concurrent edit (two admins, one draft → conflict copy) | Detection is covered: server `MasterdataConfigCoverageTest.java:360` (stale `expectedVersion` -> 409 `VERSION_CONFLICT` and writes nothing; `:385` a 422 changes nothing either), `PlatformContentStore.requireVersion` row-locks the version (`:852-863`); client `item_edit_test.dart:1898` (409 shows the conflict banner; Refresh drops the stale token and re-fetches). The **conflict copy** half is not implemented: the C3-03 design chose reload (the loser's unsaved edits are discarded after Refresh), and no endpoint or UI keeps the loser's edits as a copy. | **BLOCKED** - needs a product decision (see §3) |
| 11 | Interrupted authoring (kill mid-save → draft intact) | Server atomicity is the kill guarantee: every assembled save is one transaction (`PlatformItemService.saveAssembled` `@Transactional`), and the failure tests prove nothing partial lands - `MasterdataConfigCoverageTest.java:360` (409 writes nothing), `:385` (422 writes nothing: label + bands intact), `CategoryDraftRevisionTest.java:269` (blocked activation keeps the draft). Client recovery **added** `item_edit_test.dart:1929` - a failed save keeps the edited form state and the retry saves it. A literal process kill is not unit-testable; the single-transaction write is the mechanism that makes it safe. | ADDED |
| 12 | Tenant isolation | `server/src/test/java/com/truereport/masterdata/MasterContentTenantOwnershipTest.java:136` (platform sees every scope; tenant sees global + own), `:155` (foreign org content is a neutral 404 on read/write), `:180` (global category never writable by a tenant), `:193` (platform cannot write tenant content), `:203` (owner comes from the session, never the body), `:219` (platform create stays global; area manager cannot create), `:237` (duplicate-to-customize owns the caller org), `:251` (platform duplicate stays global and cannot copy tenant content), `:273` (duplicate of own item stays in the same org); item-field guard `TenantOwnedOptionSetGuardTest.java:79` (C6/O6-01) | COVERED |
| 13 | ar-RTL goldens | 17 Arabic/RTL golden assertions in the checklist area alone: `item_edit_shots_test.dart:137` (basics), `:235` (evidence), `:349` (fields), `:450` (option picker), `:507` (bands), `:520` (invalid bands), `:674` (save feedback); `item_create_shots_test.dart:43`, `:140`; `checklist_shots_test.dart:63`; `templates_shots_test.dart:113`, `:201` (ar), `:294` (builder); `option_sets_shots_test.dart:76`, `:277`; `w6_shots_test.dart:65`, `:185`. Whole-app count and other apps: `docs/qa/loc-simplification/L6-READINESS.md` row 8 (55 RTL goldens: platform 19, workshop 19, technician 17) | COVERED |

Totals: **13 rows → 7 covered, 5 added, 1 blocked, 0 failed.**

- Covered: 1, 5, 6, 8, 9, 12, 13.
- Added (existing coverage plus the smallest genuine missing test):
  2 (functional preset golden), 3 (exact-limit precision case),
  4 (server photo-gate 422), 7 (v2 publish -> v1 report byte test),
  11 (client failed-save retry).
- Blocked: 10 (conflict copy is not implemented - the current design is
  detect + reload).

No row failed: every added test is green and no existing test was
weakened.

## 2. Blocked rows

- **Row 10 - concurrent edit -> conflict copy.** Today two admins editing
  one item draft are protected from silent overwrite: the second save is a
  409 `VERSION_CONFLICT` (row-locked `expectedVersion`) and the client
  offers only Refresh, which reloads the server draft. What does not exist
  is the matrix's "conflict copy": the loser's local edits are lost on
  reload. Building it needs a product decision (keep the loser's payload as
  a new draft / show a side-by-side merge) and likely a server endpoint -
  out of a verification card. Recorded for the founder, not built here.

## 3. Residual risks

Carried from the C cards that reported them (not new regressions, not
fixed here):

- **Multi-point point labels (C3-02):** blocked on a schema delta -
  `platform_item_metadata` has only `multi_point BOOLEAN` and the point
  list is hardcoded server-side (`TechnicianInspectionService.multiPointIndexes`
  FL/FR/RL/RR). Editable labels need a new column/child table plus DTO and
  technician-sheet reads; the card's schema-change STOP rule excludes it.
- **JSON survivors (C2-01/C7-01, Q120):** `severity_policy_json` and
  `applicability_json` remain version payload by design; the three
  mirrored list columns were dropped in V195.
- **Field-scoped orphan option sets (O3-02):** a `FIELD:{id}` set is not
  cleaned up when its issue field is removed, issue-field ids are
  version-local (a copied draft must re-pick the set), and the picker's
  inline create sends no `domainKey`.
- **Global option code uniqueness (O5-01):** `UNIQUE(code)` is global on
  purpose; duplicate-to-customize mints `_COPY`, so a tenant can never
  reuse a global code.
- **Option-set server deltas (O2-02):** no dependency/impact endpoint for
  sets or values, set-level retire has no in-use guard or replacement
  parameter (only value retire has), no reserved code-prefix rule, set
  description absent from `OptionSetDto`/`OptionSetRequest`.
- **Concurrent-save UX:** a 409 discards the loser's unsaved edits on
  Refresh (same product gap as blocked row 10); a transport/5xx failure
  keeps the form but shows only a danger snackbar (no conflict banner) -
  the retry path is now pinned by row 11.
- **Tenant custom sets = Growth+ (Q122-adjacent):** proposed only - no
  entitlement check exists inside this module; `EntitlementService` (M3)
  is the only gate.
- **fr has no dedicated option golden** - it runs the same shared
  resolve path as ar/es (no per-locale branch).
- **Staging E2E** is unproven until the M6-03 host exists; this matrix is
  unit/widget/golden/server-integration level.
- **Shared-DB pollution:** `mvn -B verify` keeps the documented two-test
  pollution set (`ContentReviewBackfillCoverageTest.reviewQueueSummaryAndActions`,
  `EntitlementEnforcementIntegrationTest.jobMeterIncrementsWithTheCreateAndNotWithARejectedOne`)
  on a long-lived dev database; see §5.

## 4. Founder decisions (Q117-Q124)

| Decision | State |
|---|---|
| Q117 category fix shape | Default implemented (C1-01): category edits write a draft revision, activation is gated. The founder has not signed it explicitly. |
| Q118 assembled save | Implemented (C3-03): one assembled payload, single transaction, optimistic `expectedVersion`. |
| Q119 preset scope | **Open.** The doc default (all 4 presets) is implemented (C3-01). |
| Q120 JSON survivors | Settled by C7-01: 3 mirrored JSON columns dropped; `severity_policy_json` + `applicability_json` kept as genuine version payload. |
| Q121 vertical starter packs | **Open.** |
| Q122 paid differentiators | **Open** - proposed only; no entitlement check in this module. |
| Q123 | Not referenced by the C initiative plan text (grep: no hit in the C docs); nothing to decide here. |
| Q124 | **Open** (discipline starter packs, tracked with Q121). |

## 5. Verification commands (this branch)

Full transcript lives in the C8-01 session log of `PROGRESS.md`. Results:

- `client`: `flutter analyze --fatal-infos` (workspace) -> **No issues found** (129 s).
- `client`: `flutter test` -> platform_admin_app **561** (558 baseline + 3
  new), workshop_admin_app **481**, technician_app **696** - all passed,
  goldens included; the new functional-preset golden reproduces without
  `--update-goldens`.
- `server`: `mvn -B verify` (env from `server/.env.local`, never printed) ->
  **1242 run / 1 failure / 1 error / 31 skipped**, BUILD FAILURE from the
  documented shared-DB pollution set only, unchanged by this diff:
  `ContentReviewBackfillCoverageTest.reviewQueueSummaryAndActions` (51 stale
  PENDING_REVIEW es rows vs the paged queue) and
  `EntitlementEnforcementIntegrationTest.jobMeterIncrementsWithTheCreateAndNotWithARejectedOne`
  (a sibling test leaves the shared plan usage mutated -> monthly job limit).
  **Excluding those two: 1240 run / 0 failures / 0 errors / 31 skipped.**
  `CategoryItemMatrixQaTest` 1/1 inside it; `mvn jacoco:check@check` on the
  same execution data -> **All coverage checks have been met**.
- repo: `npm run gate` -> **PASS (no new findings vs baseline, 0 findings)**.

## 6. Rollback

No migration and no product code changed in this card (one server test
class, four test files extended, one golden, this document). Rollback =
revert the branch.
