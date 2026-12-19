# O7-01 readiness - full option-sets QA matrix (§23)

Status: O7-01 DONE (2026-12-19), branch `feat/o7-01-options-full-matrix`
(off `main@91204b4f`), unmerged.

This is the readiness record for the §23 testing matrix of
`docs/enterprise-plan/option-sets-redesign.md` plus the O7 acceptance rows in
`PROGRESS.md`. It is a verification card: each matrix row is mapped to an
existing test, or a missing test was added, or the row is recorded as blocked.
No product feature was rebuilt and no migration was written.

M6-11 boundary: the pen-test readiness pack is card **M6-11**
(`docs/qa/m6-11/PEN-TEST-READINESS.md`), not this card. O7-01 runs the
regression matrix and records readiness only; tenant isolation evidence here
feeds the pen-test pack.

## 1. Matrix (§23 + O7 rows → evidence)

Paths are repo-relative; `:NN` is the line of the test declaration.

| # | Row | Source | Evidence (file:line) | Verdict |
|---|---|---|---|---|
| 1 | API matrix per kind: create/update/retire × BUSINESS/STATUS/ENUM × custom/system (incl. code-locked catalogue sets) | §23 | `server/src/test/java/com/truereport/masterdata/config/PlatformOptionSetKindRulesTest.java:104` (business create), `:134` (STATUS/ENUM create locked), `:204` (rename/retire locked), `:229` (locked business set), `:241` (STATUS/ENUM value writes), `:257` (catalogue codes locked, reorder allowed); `PlatformOptionSetServiceBranchesTest.java:121` (update-to-RETIRED points at retire), `:131` (invalid status), `:200` (retire) | COVERED |
| 2 | 422 kind errors | O7 list (§23 "API matrix per kind") | `PlatformOptionSetKindRulesTest.java:134` (422 `OPTION_SET_BACKEND_DEFINED` + kind/reason), `:149` (422 `OPTION_SET_KIND_INVALID`), `:204`, `:241`; HTTP `MasterdataConfigCoverageTest.java:504` (real 422 on create); client renders the server message `client/apps/platform_admin_app/test/checklist/option_sets_test.dart:732` | COVERED |
| 3 | Business create | O7 list | `PlatformOptionSetKindRulesTest.java:104` (creates + publishes + audits), `MasterdataConfigCoverageTest.java:508` (HTTP create, kind + capabilities served); client `option_sets_test.dart:633` (BUSINESS-only create with values + translations) | COVERED |
| 4 | Value code stability | O7 list | `server/src/test/java/com/truereport/compat/OptionSnapshotRegressionTest.java:231` (`OptionValueUpdateRequest` has no code; a label update keeps the code stored answers key on) | COVERED |
| 5 | Translation generate → review → publish | O7 list | **added** `server/src/test/java/com/truereport/masterdata/config/OptionMatrixQaTest.java:169` - machine generate lands `PENDING_REVIEW`, activation answers 409 `TRANSLATION_REVIEW_REQUIRED`, review APPROVE makes it `REVIEWED`, the same activation then succeeds (OPTION_SET name and OPTION_VALUE label). Pipeline arms `TranslationBacklogServiceBranchesTest.java:82`; gate units `PlatformOptionSetServiceBranchesTest.java:139` (activation requires approved overlays), `:258` (value drafts until live translations), `:279` (activates when provided), `:310` (value update gates activation) | ADDED |
| 6 | Reorder | O7 list | `PlatformOptionSetServiceBranchesTest.java:408` (empty/null order is a no-op, real order writes), `OptionSetRepositoryTest.java:254` (sequential order values); client `option_sets_test.dart:778` (real reorder endpoint) | COVERED |
| 7 | Retire-in-use replacement (+ byte-diff) | O7 list, §23 "replace-in-use fixture" | `PlatformOptionSetServiceBranchesTest.java:363` (409 `OPTION_IN_USE` without replacement), `:378` (unknown replacement 422), `:391` (`replaceInUse` then retire); `OptionSnapshotRegressionTest.java:185` (future field links repoint, retired row kept, stored answer + pinned bytes unchanged, report projection still resolves the retired label); repository `OptionSetRepositoryTest.java:289` (`replaceInUse` deletes/updates). Client replacement step `client/apps/platform_admin_app/test/checklist/option_sets_flows_test.dart:90`, cancel `:127` | COVERED |
| 8 | Duplicate independence | O7 list | Client `option_sets_test.dart:754` (preview first, copy gets a new `_COPY` set with active values only), `option_sets_flows_test.dart:155` (`:189-190` the source set keeps its 3 values - the copy is independent); ownership of the copy `OptionSetTenantOwnershipTest.java:182` (lands in the session organisation) | COVERED |
| 9 | Snapshot history + freeze/offline | O7 list, §23 "snapshot freeze" | `OptionSnapshotRegressionTest.java:114` (rename/translation change after pin: pin wins, future pins get the new label), `:254` (legacy snapshot JSON byte-identical), `:283` (clean platform report byte-identical); technician `client/apps/technician_app/test/offline/compatibility_regression_test.dart:212` (snapshot round-trip keeps every code + frozen en/ar/es labels), `:249` (Drift cache serves the snapshot verbatim and stays branch-scoped) | COVERED |
| 10 | Tenant isolation | O7 list, §23 | `OptionSetTenantOwnershipTest.java:113` (platform sees all; tenant sees global + own), `:137` (other org's set is a neutral 404 on read/write/values/reorder), `:161` (global set readable but never writable by a tenant), `:246` (branch admin / area manager cannot write tenant sets), `:261` (capabilities follow ownership); item-config guard `TenantOwnedOptionSetGuardTest.java:79` (option + unit set rejected), `:109` (direct save), `:121` (assembled save), `:138` (platform set still persists) - the O5-01 picker leak is closed by O6-01 | COVERED |
| 11 | Capabilities matrix | O7 list | `PlatformOptionSetKindRulesTest.java:273` (kind × lock × role unit matrix), `:319` (list/get enrichment); `OptionSetTenantOwnershipTest.java:261`; HTTP `MasterdataConfigCoverageTest.java:476` (owner writable, STATUS locked reason served); client `option_sets_test.dart:558` (actions follow the DTO, never a client lock list), `:599` (read-only role), `option_sets_flows_test.dart:266` (per-reason copy) | COVERED |
| 12 | Picker integration | O7 list | `client/apps/platform_admin_app/test/checklist/item_field_option_picker_test.dart:151` (search logic), `:173` (field scope recognised per field), `:183` (grouped select), `:241` (no-results clear), `:268` (inline create capability-gated), `:284` (created value saved + auto-selected), `:327` (create errors inline), `:370` (empty picker offers a new set); goldens `item_edit_shots_test.dart:423` (1440), `:428` (390), `:433` (390 RTL), `:453` (390 200%) | COVERED |
| 13 | RTL / 200% goldens (+ 4-locale label rendering) | O7 list, §23 "4-locale label rendering + RTL" | `option_sets_shots_test.dart:66` (390 RTL), `:79` (390 200%), `:256` (retire replacement 390 RTL), `:281` (retire replacement 390 200%); picker `item_edit_shots_test.dart:433`, `:453`; label resolution `ContentLocalizerTest.java:242` (option sets and values localize), ar pin `OptionSnapshotRegressionTest.java:114`, en/ar/es snapshot labels `compatibility_regression_test.dart:212`; the 4-locale ARB UI surface is the L6 matrix (`docs/qa/loc-simplification/L6-READINESS.md`) | COVERED - fr has no dedicated option golden; it uses the same shared resolve path (no per-locale branch) |
| 14 | Field-scoped sets | O7 list | `FieldScopedOptionSetTest.java:86` (canonical `FIELD:{id}` stored), `:100` (unknown field 422), `:115` (non-FIELD domain key 422), `:130` (listing filters only when asked), `:145` (in-use re-scope 409), `:160` (unused re-scope, omitted keeps), `:177` (cross-field reference 422), `:196` (shared set unaffected); HTTP `MasterdataConfigCoverageTest.java:494` (unknown field 422 + per-field listing); picker `item_field_option_picker_test.dart:173` | COVERED |
| 15 | Publish-gate with retired values | §23 | **added** `OptionMatrixQaTest.java:214` - a RETIRED value leaves the translation required set while an active sibling of the same set stays (`TranslationBacklogService.optionValues` excludes retired sets/values); the retired-items job gate is `server/src/test/java/com/truereport/jobs/JobSecurityIntegrationTest.java:337` (retired master item blocks new jobs, pinned work untouched); retired value history stays servable `OptionSnapshotRegressionTest.java:185` | ADDED |
| 16 | Duplicate-code concurrency (parallel creates → one 409) | §23 | **added** `OptionMatrixQaTest.java:243` - two parallel HTTP creates with the same code give exactly one 201 and one 409 and exactly one row. The sequential pre-check path is `PlatformOptionSetKindRulesTest.java:165` (409 `OPTION_SET_EXISTS`); the DB unique-index race is mapped by `server/src/main/java/com/truereport/shared/error/ApiExceptionHandler.java:237` (409 `DATA_INTEGRITY_VIOLATION`) | ADDED |

Totals: **16 rows → 13 covered, 3 added, 0 blocked, 0 failed.**
All 13 covered rows were already covered by existing suites; the only genuine
gaps were rows 5, 15 and 16, each now pinned by the smallest real test in
`OptionMatrixQaTest` (3/3 green).

## 2. Blocked rows

None at the matrix level. Staging-level browser journeys are not part of this
card and remain blocked on the staging host (M6-03 / M6-11 G-05), exactly as
recorded in `L6-READINESS.md` row 15.

## 3. Residual risks

Carried from the O cards that reported them (not new regressions, not fixed
here):

- **Server deltas reported by O2-02** stay open: no dependency/impact endpoint
  for sets or values (`GovernanceService.impact` supports CATEGORY/ITEM/TEMPLATE
  only; `OptionSetRepository.optionSetInUse` is unexposed), set-level retire has
  no in-use guard or `replacementCode` parameter (only value retire has), no
  reserved code-prefix rule (the client slug is the only guard), and the set
  description is absent from both `OptionSetDto` and `OptionSetRequest`.
- **Global code uniqueness (O5-01):** `UNIQUE(code)` is global on purpose (MySQL
  treats NULL owners as distinct, so an `(organisation_id, code)` index would
  not constrain platform-global rows); duplicate-to-customize mints `_COPY`, so
  a tenant can never reuse a global code.
- **Field-scoped orphans (O3-02):** a `FIELD:{id}` set is not cleaned up when
  its issue field is removed, issue-field ids are version-local (a copied draft
  must re-pick the set), and the picker's inline create sends no `domainKey`.
- **Item picker guard:** the O5-01 cross-tenant picker leak is **closed** by
  O6-01 (`TenantOwnedOptionSetGuardTest`) - recorded as closed, not a risk.
- **Concurrency conflict code:** the parallel-create loser can answer
  `DATA_INTEGRITY_VIOLATION` instead of `OPTION_SET_EXISTS` when the race is
  real (both are structured 409s; the client maps only `OPTION_SET_EXISTS` onto
  the code line, so the loser may surface as a banner instead). Follow-up if
  the inline mapping matters.
- **Automatic identifier generation (founder decision 2026-12-16):** option
  set/value codes are still supplied by the client (`requireCode`); the
  decision to generate them server-side is documented in the plan append but
  not implemented in this module yet (API compat requires keeping the
  optional code during the transition).
- **fr option-label rendering** has no dedicated golden; it runs through the
  same shared `resolve` path as ar/es (no per-locale branch).
- **Staging E2E** is unproven until the M6-03 host exists; this matrix is
  unit/widget/golden/server-integration level.

## 4. Founder decisions still open

From `option-sets-redesign.md` §27 (O-D1..O-D5) and the questions list:

| Decision | State |
|---|---|
| O-D1 rename to Inspection Options | Implemented (O2-01). |
| O-D2 / Q114 field-specific via `domain_key` | Default accepted and implemented (O3-02); still informal - the founder has not signed it explicitly. |
| O-D3 / Q115 tenant sets: duplicate-to-customize only | Default accepted and implemented (O5-01); tenant authoring UI stays deferred. |
| O-D4 / Q116 retire requires replacement when in use | Kept as current behaviour (server enforces it for values only; set-level retire still unguarded - see risks). |
| O-D5 presentation customization | Deferred beyond M4. |
| Q122-adjacent: tenant custom sets = Growth+ | Proposed only - no entitlement check exists inside this module (`EntitlementService` is the only gate, M3). Needs a founder/plan decision. |
| Q119 (item preset scope) | Stays open in the C initiative; O7 does not answer it. |

## 5. Verification commands (this branch)

Full transcript lives in the O7-01 row/session log of `PROGRESS.md`. Results:

- `server`: `mvn -B verify` (env from `server/.env.local`, never printed) →
  **1231 run / 1 failure / 1 error / 30 skipped**. Both failures are the
  documented shared-DB pollution set, unchanged by this diff:
  `ContentReviewBackfillCoverageTest.reviewQueueSummaryAndActions` (51 stale
  PENDING_REVIEW es rows vs the paged queue) and
  `EntitlementEnforcementIntegrationTest.jobMeterIncrementsWithTheCreateAndNotWithARejectedOne`
  (a sibling test leaves the shared plan usage mutated → monthly job limit).
  **Excluding those two: 1229 run / 0 failures / 0 errors / 30 skipped.**
  `OptionMatrixQaTest` 3/3 inside it. `mvn jacoco:check@check` on the same
  execution data → **BUILD SUCCESS**.
- `client`: `flutter analyze --fatal-infos` (workspace) → **No issues found**.
- `client`: `flutter test` → platform_admin_app **558**, workshop_admin_app
  **481**, technician_app **696**, packages/l10n **47** - all passed,
  goldens included.
- repo: `npm run gate` → **PASS (no new findings vs baseline, 0 findings)**.

## 6. Rollback

No migration and no product code changed in this card (one test class added,
this document). Rollback = revert the branch; O5's V193 (the last option-set
migration) remains forward-only and its documented rollback is "ignore the
column".
