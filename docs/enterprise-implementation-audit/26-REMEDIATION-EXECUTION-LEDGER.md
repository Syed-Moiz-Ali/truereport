# 26 - Remediation Execution Ledger

Remediation commits on `feat/enterprise-remediation` (2026-12-21):
`741b8b62` DEC-02 · `110c3003` DEC-01 · `073dd41c` TCH-02/JC-02-SRC/REP-01/TI-01 ·
`92378b51` audit documents.

One row per remediation card (REC IDs from `25-RECONCILIATION-REGISTER.md` §5).
Status: `DONE` (implemented + tests executed and recorded), `IN PROGRESS`,
`FOUNDER DECISION`, `BLOCKED` (with reason), `TODO`.

| Card | Finding | Status | Changed | Tests executed | Evidence |
|---|---|---|---|---|---|
| REC-01 | DEC-02 technician assignment | **DONE** | `identity/AuthService` (technician refusal on both select endpoints, one-assignment login resolution with blocked states, stale-refresh guard), technician sign-in blocked copy, new `TechnicianAssignmentIntegrationTest`, updated `TechnicianJobCreateHttpTest` | Final batch on fresh Testcontainers MySQL 8.4: **55/55 pass** (incl. `TechnicianAssignmentIntegrationTest` 6/6, `JwtV2ScopeIntegrationTest` 8/8, `TechnicianJobCreateHttpTest` 22/22). Live probe before the fix: technician select-organisation 200/ORG. Client blocked-copy tests 3/3 | `evidence/mvn-remediation-final-batch.log`, `evidence/mvn-dec02-tests.log`, `evidence/dec02-runtime-probe.log` |
| REC-02 | DEC-01 generated identifiers | **DONE** (residual: duplicate flow still sends a derived code) | Server: new `GeneratedMasterCodes`; `MasterContentService` (category, item, reason, equipment, dropdown, dropdown value); `PlatformOptionSetService` (set + value); `ItemCreateRequest`/`CatalogItemRequest` no longer require codes. Client: item create and category sheet code fields removed; option editors send no code on create | `MasterContentCoverageTest` 6/6 and `OptionMatrixQaTest` 4/4 (both include the new generation/rename/parallel tests) in the final batch; platform suite 556/556; `flutter analyze` clean | `evidence/mvn-remediation-final-batch.log`, `evidence/flutter-platform-test-dec01.log` |
| REC-03 | OFF-01 offline data protection | **FOUNDER DECISION** (assessment delivered) | `docs/qa/off-01/OFFLINE-DATA-PROTECTION-ASSESSMENT.md`: full local-data inventory, threat model, options A-D with trade-offs, recommendation A (SQLCipher + secure-storage key, web residual), rooted-device test plan | No code acceptance test until the founder chooses; the pilot gate stays OPEN | assessment doc |
| REC-04 | INT-01 org branch list | **DONE** | Workshop-app branch chooser (`branch_selection_page.dart`): lists `GET /api/v1/org/branches` via the existing `transferBranchesProvider` (server-scoped: ORG_OWNER/ORG_ADMIN all active branches, AREA_MANAGER assigned subset), with loading/empty/error states; memberships are the offline/API-failure fallback under a retry banner (never blank); selecting still runs M1-06 `TenantSwitch.switchWorkshop` -> select-workshop. Server endpoint already existed (M2-06 `OrgDirectoryController`), no server change; no ARB change (reused `wsBranch`, `error`, `signInSubtitle`, `signOut`, `genericError`, `retry`) | `flutter test` workshop app **513/513** (8 new in `test/auth/branch_selection_test.dart`: server list wins over memberships, AREA_MANAGER subset, offline fallback, retry re-fetch, error without memberships, empty directory, loading, selection calls select-workshop); `flutter analyze --fatal-infos` client workspace: no issues; `npm run gate`: PASS 0 findings | `evidence/flutter-workshop-test-rec04.log` |
| REC-05 | MPI-01 configurable points | TODO | - | - | - |
| REC-06 | TCH-01 score tolerance + reason | TODO | - | - | - |
| REC-07 | M5-PUSH client push | TODO (also needs APNs/FCM credentials) | - | - | - |
| REC-08 | REP-01 pdfReady guard | **DONE** | `ReportService.platformAdminForJob`: `pdfReady = renderable(snapshot) && active link` | `ReportServiceCoverageTest` 5/5 on a fresh MySQL 8.4 container, incl. the new empty-snapshot assertion (`pdfReady=false`, PDF endpoint 409) | `evidence/mvn-rep01-tests.log` |
| REC-09 | BRND-01 server subdomain filter | TODO (design decision recorded: client-side resolution shipped) | - | - | - |
| REC-10 | TCH-02 server Start endpoint | **DONE** (server); client not yet wired | `POST /api/v1/technician/jobs/{id}/start` in `TechnicianInspectionController`; idempotent `TechnicianInspectionService.startJob`; `JOB_STARTED` audit + history | `TechnicianJobCreateHttpTest.explicitStartIsServerSideAndIdempotent` in the 22/22 green class | `evidence/mvn-remediation-final-batch.log` |
| REC-11 | TCH-03 evidence residuals | TODO | - | - | - |
| REC-12 | R3-LANG report language | TODO | - | - | - |
| REC-13 | M0-TZ timezone display | **DONE** | MembershipDto.timezone (additive) from the branch, domain Membership.timezone, workshop settings plate row settings-branch-timezone | Workshop settings_test 16/16 (incl. the new timezone case); full workshop suite re-run | client/apps/workshop_admin_app/test/settings/settings_test.dart |
| REC-14 | JC-02-SRC source field | **DONE** | `JobSummaryDto.source` (additive) + `withSource` set on the technician create response | Asserted in `TechnicianJobCreateHttpTest` (22/22 green) | `evidence/mvn-remediation-final-batch.log` |
| REC-15 | DOC-01 tracker/docs reconciliation | IN PROGRESS | This audit folder and `PROGRESS.md` updated; the enterprise-plan PROGRESS card table still needs the final reconciliation pass | - | - |
| REC-16 | TI-01 test isolation | **DONE** (test-only) | `EntitlementEnforcementIntegrationTest` restores the plan limits/subscription status it mutates; `ContentReviewBackfillCoverageTest` filters the global review queue to its entity type | Both classes pass in the final batch on a fresh container | `evidence/mvn-remediation-final-batch.log` |
| REC-17 | TI-02 log/discovery traceability | **CLOSED (observation)** | No coverage loss: running every file individually sums to exactly the suite totals (748/504/556); logs are UTF-16LE from PowerShell Tee-Object, which naive parsers miss. Recorded in `20-CONSOLIDATED-DEFECT-REGISTER.md` TI-02 | All 211 files executed individually | `evidence/flutter-*-test-individual.log` |
| REC-18 | ARCH-01 service split | TODO (P2) | - | - | - |
| REC-19 | C-DELTA-1 legacy fold-in | TODO (P2) | - | - | - |
| REC-20 | TPL0-01 basis | **FOUNDER DECISION** | - | - | - |

Notes:
- Targeted Maven runs end with BUILD FAILURE from the JaCoCo coverage check because only a subset of
  classes ran; every test in them passed. Coverage is proven by the full-suite run
  (`22-TEST-EVIDENCE-REGISTER.md`).
- No card is marked DONE from a developer report; each DONE row above has an executed test output.
