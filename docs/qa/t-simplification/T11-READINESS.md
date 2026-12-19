# T-11 readiness - technician full-matrix QA (offline, migration, RTL, tenant switch)

Status: T-11 DONE (2026-12-20), branch `feat/t-11-full-matrix-qa`
(off `main@d2676c5c`), unmerged.

This is the readiness record for the T-11 matrix of
`docs/enterprise-plan/technician-redesign.md` (T8 card: full-matrix QA over
offline, migration, RTL and tenant switch) plus the acceptance rows of the
T-01..T-10 cards it depends on. It is a verification card: each matrix row is
mapped to an existing test, or a missing test was added, or the row is recorded
as blocked. No product feature was rebuilt and no migration was written.

M6-11 boundary: the pen-test readiness pack is card **M6-11**
(`docs/qa/m6-11/PEN-TEST-READINESS.md`), not this card. T-11 runs the
regression matrix and records readiness only; tenant-isolation evidence here
feeds the pen-test pack.

## 1. Matrix (T-11 dimension -> evidence)

Paths are repo-relative; `:NN` is the line of the test declaration.
`T` = `client/apps/technician_app/test`.

### 1.1 Offline

| # | Row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 1 | Airplane boot (startup offline) | `T/bundled_locale_test.dart:315` - signed-in shell renders the bundled ARB strings with airplane connectivity, a throwing jobs request and zero bundle fetches | COVERED |
| 2 | Offline create | `T/jobs/new_job_test.dart:123` (UI create while offline is queued as a LOCAL job); `T/offline/offline_job_replay_test.dart:280` (scoped `offline_jobs` row + `job_create` op, scope from the session, never the payload) | COVERED |
| 3 | Offline assess | `T/inspection/item_assessment_controller_test.dart:479` (network failure queues offline and reports offline success); `T/offline/offline_job_replay_test.dart:342` (reconnect drains the create first, remaps dependents to the server id, local assessment rows follow) | COVERED |
| 4 | Offline evidence | `T/sync/sync_service_drain_test.dart:264` (clean drain: assessments first, evidence uploaded once); `T/offline/offline_job_replay_test.dart:375` (evidence is held, never sent, until the job create succeeds); `T/inspection/evidence_strip_test.dart:155` (offline-queued rows badge as queued) | COVERED |
| 5 | Sync drain | `T/sync/sync_service_drain_test.dart:264`, `:298` (forced conflict kept with both payloads, use-server drains), `:339` (interrupt after upload - retry resumes without duplicating evidence) | COVERED |
| 6 | Rejected-retained | `T/offline/offline_job_replay_test.dart:412` (suspended-org replay is rejected but retained and syncs after reactivation), `:527` (a rejected queue counts as pending work, not as synced) | COVERED |
| 7 | Storage quota | `T/offline/storage_lifecycle_test.dart:103` group (usage measured `:104`, active job pinned by queued work `:154`, resolved conflicts evictable / open kept `:176`, idempotent `:209`), post-confirm cleanup `:225`, low-storage indicator `:359` | COVERED |
| 8 | Sign-out keeps queue | `T/offline/offline_scope_test.dart:207` (wipe clears cache, keeps queue + evidence + unresolved work), `:280` (the sign-out cleanup provider actually wipes the bound store) | COVERED |

### 1.2 Migration

| # | Row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 9 | Drift v1 -> v2 | `T/offline/offline_schema_v2_test.dart:109` (version bump + scoped columns on every table), `:134` (v1 rows survive, queue included, unattributed), `:169` (migrated schema equals a fresh v2 schema column-for-column), `:189` (scope indexes exist) | COVERED |
| 10 | Pin v3 compatibility | `T/inspection/stage_grouping_test.dart:148` (stages + per-item stage fields survive the offline cache round-trip), `:189` (a pre-v3 cache without stages keeps the flat board), `T/inspection/field_role_test.dart:142` (v3 `fieldRole` kept; old cache replays by legacy code), `T/offline/compatibility_regression_test.dart:212` (served snapshot round-trips without losing a code or a frozen label) | COVERED |

### 1.3 RTL (Arabic goldens)

| # | Row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 11 | Bay | `T/jobs/bay_shots_test.dart:427` (`bay_390_rtl`) | COVERED |
| 12 | Board | `T/inspection/job_board_shots_test.dart:374` (`job_board_390_rtl`) | COVERED |
| 13 | Item sheet | `T/inspection/item_sheet_shots_test.dart:398` (`item_sheet_390_rtl`) | COVERED |
| 14 | Stage display | `T/inspection/job_board_shots_test.dart:454` (`job_board_stages_390_rtl`, added by T-10) | COVERED |
| 15 | Sign-in | `T/auth/signin_shots_test.dart:140` (`signin_390_rtl`) | COVERED |

The whole-app Arabic surface (boot, all four bundled locales, direction) is the
L6 matrix (`docs/qa/loc-simplification/L6-READINESS.md`); 17 RTL goldens exist
in this app.

### 1.4 Tenant switch

| # | Row | Evidence (file:line) | Verdict |
|---|---|---|---|
| 16 | Branch switch rebinds | `T/offline/offline_scope_test.dart:168` (store: data hidden under the new branch, not deleted, visible again after switching back), `:100` (another branch never sees the first queue or cache); the session -> scope mapping is **added**, `T/offline/offline_scope_test.dart:295` group: the active branch, its organisation and the user map to the scope (`:316`), the branch membership organisation is the fallback (`:323`), and a branch switch keeps the account key while the workshop changes (`:345`) | ADDED |
| 17 | Account change wipes | `T/offline/offline_scope_test.dart:182` (account data wiped; queue, evidence, unresolved assessment and conflict kept); the added `:345` test pins that an account change is exactly what changes the account key | COVERED |
| 18 | Technician cannot switch (management decision 2026-12-16) | `T/jobs/bay_page_test.dart:788` (assigned workshop is read-only: no selector or switcher); `T/profile/profile_page_test.dart:475` (read-only assignment chip, no menu affordance); the added `:295` group proves only the active assignment is mapped to the offline scope. Server side is open - see risks | COVERED (client) |

## 2. T-card acceptance rows

| # | Card | Evidence (file:line) | Verdict |
|---|---|---|---|
| 19 | T-01 persisted skip/N-A/unable + completion blockers | `T/offline/offline_skip_persistence_test.dart:69` (NOT_CHECKED in the row and op payload), `:85` (unable keeps its reason for replay); controller skip/safety rules in `T/inspection/item_assessment_controller_test.dart`; server blockers in `TechnicianSkipStatesTest` (server suite) | COVERED |
| 20 | T-02 autosave + exit protection + crash recovery | `T/inspection/item_sheet_test.dart:2454` (TEXT autosave queues one clean op), `:2501` (invalid NUMBER is never autosaved), `:2541` (dirty close asks stay/discard/save), `:2625` (crash simulation: typed TEXT recovered from the store) | COVERED |
| 21 | T-03 score consistency | `T/inspection/item_score_test.dart:59` (resolution order mirrors the server), `T/inspection/baseline_defects_test.dart:243` (cleared banded score blocks with `scoreRequired`, never a silent server default) | COVERED (see risk on override reason / server tolerance) |
| 22 | T-04 sync reliability | `T/offline/sync_backoff_persistence_test.dart:90` (backoff survives restart), `:145` (capped), `:169` (429 Retry-After honoured); `T/sync/conflict_preservation_test.dart:160` (retry never deletes an unresolved conflict), `:177` (resolution audit trail); `T/sync/item_sync_indicator_test.dart:61` (per-item states), `:125` (job aggregation) | COVERED |
| 23 | T-05 storage lifecycle | `T/offline/storage_lifecycle_test.dart:103` (quota/eviction), `:225` (post-confirm cleanup keeps the report snapshot), `:286` (drain cleans a settled job end to end), `:308` (orphan sweep) | COVERED |
| 24 | T-06 field roles replace magic codes | `T/inspection/field_role_test.dart:84` (legacy mapping mirrors the server), `:118` (old snapshot falls back to the code), `:142` (offline round-trip + old cache replay), `:155` (explicit role wins over a conflicting code) | COVERED |
| 25 | T-07 dynamic measurement | `T/inspection/measurement_execution_test.dart:131` (field-scoped bands), `:223` (any served point list), `:284` (per-field precision), `:411` (legacy MEASUREMENT rows keep working) | COVERED |
| 26 | T-08 home/board/start flow | `T/inspection/job_board_test.dart:501` (start-required matrix), `:521` (ready job locked behind Start), `:539` (Start unlocks and only then opens an item), `:559` (in-progress has no gate); read-only assignment `T/jobs/bay_page_test.dart:788` | COVERED (client; no server `/start` endpoint - see risks) |
| 27 | T-09 evidence UX unification | `T/inspection/evidence_state_test.dart:100` (shared state vocabulary), `:148` (retryable stays failed, permanent is rejected), `:210` (slots come from the item rules); unified goldens in `T/inspection/evidence_unified_shots_test.dart` | COVERED |
| 28 | T-10 stage display | `T/inspection/stage_grouping_test.dart:125` (incomplete prerequisite blocks), `:148` (offline round-trip), `:178` (board grouping defaults to the first incomplete stage); `T/inspection/job_stage_display_test.dart:226` (stage switch shows the header and blocked rows with reason); RTL golden `T/inspection/job_board_shots_test.dart:454` | COVERED |

Totals: **28 rows -> 27 covered, 1 added, 0 blocked, 0 failed.**
All rows were already covered except the tenant-switch mapping, where the
store-level rebind/wipe semantics were tested but the `OfflineScope.fromSession`
mapping that decides them had no direct test; the smallest real test was added
(`offline_scope_test.dart:295`, 4 tests, all green). No existing test was
weakened.

## 3. Blocked rows

None at the matrix level. Staging-level browser journeys are not part of this
card and remain blocked on the staging host (M6-03), exactly as recorded in
`L6-READINESS.md` row 15.

## 4. Residual risks

Carried from the T cards that reported them (not new regressions, not fixed
here):

- **Vehicle cover has no offline state (T-09):** an offline-captured vehicle
  photo is queued and visible in the upload queue, but the vehicle banner/thumb
  derive from the served row + local queue and have no dedicated offline badge
  of their own.
- **Rejected evidence reason is session-only (T-09):** the server reason is
  shown on the rejected row, but it is not persisted locally - after a restart
  the row is rejected without the reason until the job is re-fetched.
- **Multi-point point labels are schema-blocked (C3-02, carried through
  T-07):** `platform_item_metadata` has only `multi_point BOOLEAN`; the point
  list is the hardcoded FL/FR/RL/RR set server-side. The client renders any
  served list, but editable/custom labels need a schema delta.
- **Pin guarantees (M1-12):** now DONE (2026-12-19) - the earlier "M1-12 not
  done" risk is closed. The v3 pin is verified server-side
  (`SnapshotPinGuaranteesIntegrationTest`) and the client compatibility pack
  pins pre-v3 caches (row 10 above).
- **T-08 has no server Start endpoint:** explicit Start is a client gate; the
  job still moves to IN_PROGRESS inside the first saved assessment. T-08
  reported the endpoint delta (`POST /api/v1/technician/jobs/{id}/start`); not
  built here.
- **T-03 remainder:** the server still recomputes scores at completion instead
  of rejecting a mismatched client score beyond a tolerance, and a manual score
  override has no reason field (design §4). The client now mirrors the server
  resolution so a mismatch cannot normally be produced.
- **Technician switching is client-enforced only:** the technician app has no
  switcher and never calls the select endpoints, but
  `AuthService.selectOrganisation/selectWorkshop` still authorize any caller
  with raw membership access (`TechnicianJobCreateHttpTest:548` uses a
  technician select to reach the ORG-scope 403). Server-side refusal for
  technician tokens is not implemented - it belongs to the management-transfer
  work (M1-03/M2-06), not to this QA card.
- **Staging E2E** is unproven until the M6-03 host exists; this matrix is
  unit/widget/golden level.

## 5. Founder decisions still open

| Decision | State |
|---|---|
| Q137 transfer with unsynced work | **Open.** Current behaviour is the 2026-12-16 default: unsynced work stays bound to the original user/org/workshop, is never moved by a transfer and is never deleted (matrix rows 8/16/17 pin the retention). The management recovery/reconciliation process is not built. |
| Q138 cross-organisation transfer | **Open.** The decision text requires Platform Admin or explicit dual-tenant authorization; `M2-06` is the proposed cockpit. No implementation in this card. |
| Q140 offline retired templates | **Default applied** (M1-12): replay of a retained, captured version is accepted even when retired; new online jobs are blocked. The founder has not signed it explicitly. |
| Q131-Q134 (initiative §10) | Still open as written: signature policy, stage enforcement depth, overall-score aggregation, Drift modernisation. None blocks this matrix. |

## 6. Verification commands (this branch)

Full transcript lives in the T-11 session log of `PROGRESS.md`. Results:

- `client`: `flutter analyze --fatal-infos` (workspace) -> **No issues found**
  (42.5 s).
- `client/apps/technician_app`: `flutter test` -> **744/744 passed** on the
  baseline tree, **748/748** after the 4 added `fromSession` tests - goldens
  included, no golden changed.
- `server`: not run - no server file changed. `mvn -B verify` was therefore
  not needed and the documented shared-DB pollution set does not apply.
- repo: `npm run gate` -> **PASS (no new findings vs baseline, 0 findings)**.

## 7. Rollback

No migration and no product code changed in this card (one test file extended,
this document, one PROGRESS.md session-log line). Rollback = revert the branch.
