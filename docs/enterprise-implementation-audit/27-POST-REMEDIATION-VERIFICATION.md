# 27 - Post-Remediation Verification

Verification of the remediation work in `26-REMEDIATION-EXECUTION-LEDGER.md`.
Baseline: the audit revision `5f914e2` plus REC-00 (docs), so the code baseline is
unchanged `main` code. Docker Desktop was started for this pass, so backend runs
below used a **fresh Testcontainers MySQL 8.4** container, not the shared DB.

## Executed after the fixes

| # | Check | Result | Log |
|---|---|---|---|
| 1 | `mvn -B test -Dtest=TechnicianAssignmentIntegrationTest,JwtV2ScopeIntegrationTest,TechnicianJobCreateHttpTest,MasterContentCoverageTest,OptionMatrixQaTest,EntitlementEnforcementIntegrationTest,ContentReviewBackfillCoverageTest` on a fresh MySQL 8.4 container | **55 tests / 0 failures / 0 errors** - all pass. (The build then fails the JaCoCo coverage check because only 7 classes ran; that is expected for a targeted run and not a test failure.) | `evidence/mvn-remediation-final-batch.log` |
| 2 | DEC-02 dedicated class | `TechnicianAssignmentIntegrationTest` 6/6: technician select-org 403, select-branch 403, login lands on the assigned branch, two assignments -> 409 conflict, disabled assignment -> 403 blocked, stale ORG refresh row -> 401, management selects still 200 | same log |
| 3 | DEC-01 generation tests | `MasterContentCoverageTest` 6/6 (category generate + rename keeps code, item generate, legacy reason generate) and `OptionMatrixQaTest` 4/4 (set/value generate, same-name uniqueness, explicit code kept) | same log |
| 4 | TCH-02 / JC-02-SRC | `TechnicianJobCreateHttpTest` 22/22 incl. `explicitStartIsServerSideAndIdempotent` and the create response `source` assertion | same log |
| 5 | TI-01 isolation | The two previously failing classes pass in the same fresh-container run | same log |
| 6 | Platform Flutter suite after DEC-01 UI changes | **556/556** green (goldens deliberately regenerated: 11 PNGs, only the item-create and category-sheet screens whose code field was removed) | `evidence/flutter-platform-test-dec01.log` |
| 7 | `flutter analyze --fatal-infos` | clean | - |
| 8 | Technician sign-in tests (incl. new blocked-copy test) | 11/11 across `signin_semantics`, `signin_shots`, `signin_assignment_blocked` | - |

## Verified by live probe (before the DEC-02 fix)

`evidence/dec02-runtime-probe.log`: technician login -> WORKSHOP; `POST
/auth/select-organisation` -> **200 / ORG scope** (the violation); admin and
platform selects -> 200; previous token -> 401 after a select. The fix now refuses
the technician server-side (test #2).

## Not verified in this pass

| Item | Why | Status |
|---|---|---|
| Full backend suite on a fresh container | Earlier attempt was OOM-killed by the Docker VM; the shared-DB full run is recorded in `22-TEST-EVIDENCE-REGISTER.md` | BLOCKED (container memory) |
| JaCoCo gate after the fixes | The full-suite exec data from the audit revision is still valid; a targeted run cannot satisfy the 83%/66% floor. Re-run with the next full verify | PENDING |
| Native-device tests | No device/emulator | BLOCKED |
| Staging/browser journeys | No staging host | BLOCKED |

## Conclusion

The five code fixes in this pass are green at the test level on a clean MySQL 8.4
container and the three Flutter suites affected are green. The final full-suite gate
(`mvn -B verify` + JaCoCo) must be re-run once the remaining remediation cards are in,
because a targeted subset cannot prove whole-project coverage.
