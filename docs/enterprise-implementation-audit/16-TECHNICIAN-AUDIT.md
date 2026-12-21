# 16 - Technician Initiative (T0-T11 + JC) Audit

Audited at HEAD `5f914e2`. Plan sources: `technician-redesign.md`,
`technician-job-creation.md`, `reconciliation-audit.md` (offline device protection),
`00-decisions.md` (management-controlled assignment).
Evidence: technician suite **748/748 green**, backend suite
(`inventory/surefire-summary.tsv`), `docs/qa/t-simplification/T11-READINESS.md`.

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| T0-01 | Baseline defect tests (skip loss, autosave hole, score mismatch) | `baseline_defects_test.dart` in the green technician suite; defects were reproduced before fixes | VERIFIED_COMPLETE |
| T-01 | Persisted skip/N-A/unable states + completion blockers | Client state machine (`item_skip_state.dart`, `item_skip_actions.dart`), server `TechnicianSkipStatesTest` 1/1 + `TechnicianGuardsCoverageTest` 8/8 green; reason required for UNABLE; safety items cannot skip | VERIFIED_COMPLETE |
| T-02 | Autosave text/numeric + exit protection + crash recovery | `autoSaveArmed` on every write path (`item_assessment_controller.dart:128-231`), discard dialog/PopScope, re-seed from Drift; widget tests green | VERIFIED_COMPLETE |
| T-03 | Score consistency rule | `item_score.dart` mirrors the server; `item_score_test.dart` 22 cases green. **Remainder:** server still recomputes instead of rejecting a mismatched score, and a manual override has no reason field | PARTIALLY_IMPLEMENTED |
| T-04 | Sync reliability (persisted backoff, conflict preservation, indicators) | Two additive `sync_operations` columns, conflict state machine guard, per-item indicators; tests green | VERIFIED_COMPLETE |
| T-05 | Storage lifecycle (quota, eviction, post-confirm cleanup) | `storage_lifecycle.dart`, `storage_lifecycle_test.dart` green | VERIFIED_COMPLETE |
| T-06 | Field-role metadata replaces magic codes | Server `FieldRoleTest` 7/7; client keys on roles | VERIFIED_COMPLETE |
| T-07 | Dynamic measurement execution (field-scoped bands, points, precision) | Field-scoped band matching and precision delivered; **point labels still the hardcoded FL/FR/RL/RR seed** (`TechnicianInspectionService.java:1624-1638`) because the schema has only `multi_point BOOLEAN` | PARTIALLY_IMPLEMENTED (MPI-01) |
| T-08 | Home/board/start-flow redesign | Client delivered (home/board groups, contextual assignment sheet, Start gate); **no server Start endpoint** - IN_PROGRESS still happens on first saved assessment | PARTIALLY_IMPLEMENTED |
| T-09 | Evidence UX unification | Shared evidence vocabulary for vehicle/item/document states; green suite. Residuals: vehicle cover has no offline badge; rejected-evidence reason is session-only | VERIFIED_COMPLETE (documented residuals) |
| T-10 | Stage display (grouping + blocked reasons) | Board groups by pinned stage order with blocked reasons; `StagedReportIntegrationTest` 1/1 | VERIFIED_COMPLETE |
| T-11 | Full-matrix QA (offline, migration, RTL, tenant switch) | `T11-READINESS.md` matrix; 748-test technician suite green; staging E2E remains blocked by the absent staging host | PARTIALLY_IMPLEMENTED (staging row external) |

## Broader technician requirement checks

| Requirement | Evidence | Classification |
|---|---|---|
| Technician authentication | Technician sign-in on the technician suite, JWT v2 backend tests | VERIFIED_COMPLETE |
| Assigned jobs + accept/decline | Service paths and tests green | VERIFIED_COMPLETE |
| Self-created jobs (JC-01..06) | See `04-M1-TENANCY-AUDIT.md` | VERIFIED_COMPLETE |
| Org/branch restrictions | Client has no selector; **server select endpoints still accept technician sessions** (`T11-READINESS.md:121-127` admits it) | CONTRADICTS_APPROVED_DECISION (DEC-02) |
| Eligible templates + creation permissions | self-service gate + branch/per-tech toggles (V172/V173) | VERIFIED_COMPLETE |
| Dynamic questionnaires, measurement entry, multi-point, evidence | Served from the pinned snapshot (`pin.require`); evidence photo/video/document flows | VERIFIED_COMPLETE (points MPI-01) |
| Mandatory validation, skip/unable, progress, save/resume, completion, signature/consent | Server blockers + client flows; signature policy today required (Q131 open) | VERIFIED_COMPLETE |
| Review/correction workflows | Workshop review/reject/reopen flows green | VERIFIED_COMPLETE |
| Offline job creation/inspection/sync/conflict resolution | Drift v2 scope, `offline_jobs`, held dependents, rejected-retained, conflict screens; offline suites green | VERIFIED_COMPLETE |
| Data protection (offline DB) | Drift DB is **plaintext** (no SQLCipher), evidence photos contain plates/documents. The approved reconciliation-audit requirement - a written SQLCipher/file-protection/residual-risk assessment plus a rooted-device acceptance test before pilot - **has no artifact in the repo** | PARTIALLY_IMPLEMENTED (OFF-01) |
| Session expiry | Refresh rotation/reuse detection (M0/M1), token TTLs | VERIFIED_COMPLETE |
| Staff suspension/transfer | Transfer cockpit revokes sessions; suspension path exists | VERIFIED_COMPLETE |
| Job/report history | Per-branch history preserved; snapshot pinning; historical regression tests green | VERIFIED_COMPLETE |

## Gaps

- **DEC-02 (HIGH)** - server-side technician switching refusal missing.
- **OFF-01 (HIGH, pilot gate)** - offline device data-protection assessment and
  rooted-device acceptance test required by the approved reconciliation audit
  were not produced; the DB remains unencrypted.
- **MPI-01 (MEDIUM)** - multi-point labels hardcoded.
- **TCH-01 (MEDIUM)** - T-03 remainder: server silently recomputes scores and a
  manual override has no reason field.
- **TCH-02 (LOW)** - no server-side explicit Start endpoint (client gate only).
- **TCH-03 (LOW)** - rejected evidence reason not persisted across restart;
  vehicle cover has no offline badge.
