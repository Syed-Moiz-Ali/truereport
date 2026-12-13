# EXECUTIVE — AUDIT.2 certification verdict

## Verdict: CERTIFIED (CERT.1, 2026-12-13 — tag `v0.4.0-certified`)

The AUDIT.2 caveats are closed: platform template approval is completable (second-admin path, FIX.2 `2c949c2c`), the first-save lost-update window is shut (FIX.1 `d8fa5165`), German is demoted behind the go-live gate (FIX.1 `0a5cb1bd`), the API contract documents the full error envelope on every operation plus the public `/r/*` surface including 410 semantics (FIX.2 `0873c487`, FIX.3 `20087e51`), offline evidence drains transactionally with conflict recording (FIX.3 `ac89da76`), published evidence minimums are honored exactly (FIX.3 `c70dbc26`), multipart failures use the one standard envelope (FIX.3 `b48e24cd`), and publish blockers aggregate (FIX.3 `4834862e`). Evidence: `FIX1-VERIFY.md` + `evidence/audit2/FIX1-verify.json`, `FIX2-VERIFY.md` + `evidence/fix2/FIX2-verify.json`, `FIX3-VERIFY.md` + `evidence/fix3/FIX3-verify.json` (all live re-runs PASS with DB asserts). FIX.4 (post-certification) closes the four UX residuals: approvals inbox + template diff (`0ff186c0`), delivery readiness/allowlist surfacing (`c9abd248`), per-string translation generation in the readiness dialog (`6013473c`), and technician conflict-diff polish (`9af036a9`) — see `FIX4-VERIFY.md` + `evidence/fix4/FIX4-verify.json`.

CERT.1 gate numbers on HEAD `d9b97cb6` (pre-certification code): `mvn -B test` 154 run / 0 failures (4 skipped); Flutter technician 450, workshop 281, platform 360 — all passed; `npm run gate` PASS (0 findings); platform bundle parity 8/8 PASS. CI run `49088077136` green on the same HEAD. FIX.4 gates on code HEAD `77fbe5b9`: `mvn -B test` 157 run / 0 failures (4 skipped); Flutter technician 455, workshop 286, platform 373 — all passed; `npm run gate` PASS (0 findings); bundle parity 8/8 PASS. CI run `49123606393` green on that HEAD.

Residual backlog is UX/deferred only (no correctness blockers). The four FIX.4 residuals are closed (IMP-09 inbox+diff, IMP-47 readiness, IMP-03 per-string generate, IMP-25 diff polish); what remains is the deferred register in GAPS.md (unknown-id/pagination consistency, chips/responsive polish, bundle caching, health fix-its). Clean-install replay remains proven by CI fresh-container boot-twice, not locally.

## The numbers

| Metric | Value | Source |
|---|---|---|
| Server coverage (JaCoCo) | LINE **39.9%** (7643/19167), BRANCH **25.6%**, METHOD 38.5%, CLASS 59.4% (721 classes, 34 controllers; lowest PublicReportController 6.1%) | COVERAGE.md |
| Flutter coverage (lcov lib/) | platform **81.9%**, workshop **77.7%**, technician **80.2%** | COVERAGE.md |
| API happy-path coverage | Wave B executed **92 DB-asserted cases** across auth/workshops/staff/categories/options/items/templates/documents/languages/translations/jobs/assessments/evidence/signature/reports/delivery/sync/conflicts; ENDPOINTS.md flags happy-run per op (82 rows heuristic-flagged + AUDIT.1 GET happy for reads) of 252 documented + 7 public ops | EXECUTION.md, ENDPOINTS.md |
| DB-asserted mutations | ~70 PASS cases with SQL before/after or post-hoc row verification (Part 1 snapshot bug disclosed + verified in B-db-verify-part1.json) | evidence/audit2/B-cases*.jsonl |
| Screens observed | 46 OBS screen entries (OBS-01…46) + 14 API-group entries (47…60) — every brief-listed screen covered at least as PARTIAL/BLOCKED with reason | OBSERVATIONS.md |
| Roles | anon, platform, workshopA, workshopB, techA (+techB carry-over) | Q2/Q5 + Wave B tenant cases |
| i18n | EN/AR walked visually; ES/FR bundle-quantified (identical-to-EN: ES 9–24%, FR 5–18%, AR 8–12%, **DE 99.8%**) | I18N.md |
| A11Y | Static scan (152 IconButtons, 30% tooltip-adjacent; 199 Semantics), computed contrast (1 FAIL pair at 4.48), focus-ring verified; SR pass NOT RUN | A11Y.md |
| Large data | 5,000 jobs: list p50 104ms, search 103ms, workshop dashboard 233ms, platform dashboard 97ms; 5,000 audit rows: limit=100 p50 122ms; seeds cleaned (0 remaining) | evidence/audit2/D-large2.json |

## Top 10 risks (AUDIT.2-time record — all ten resolved by FIX.1–FIX.3; see FINDINGS.md status tables)

1. **A2-NEW-01 [S2]** Create-vs-create lost update (both sync + direct PUT) — silent assessment loss in the exact race offline fieldwork creates.
2. **D-FF-02 [S1]** Platform template approval unreachable single-admin.
3. **A-FF-10 [S1]** Committed dev secrets (rotate/untrack) — unchanged since AUDIT.1.
4. **A2-NEW-03 [S2]** German LIVE but ~99.8% English bundles.
5. **A-FF-02 [S2]** Zero documented error contract (252 ops).
6. **A-FF-03 [S2]** Empty-body backfill mass-enqueue defaults.
7. **D-FF-11/D-C2 [S2]** Offline drain + conflict window (refined, still open).
8. **D-FF-03/05 [S2]** Evidence-rule hardcode + dropped create-time translations.
9. **A-FF-05/D-FF-01 [S2]** Empty-reason deactivation; disabled-workshop sign-in.
10. **GAP-U3 [S2]** Skeleton-forever error states (no retry surface) across platform lists.

## Improvement plan (see ../IMPROVEMENTS.md IMP-01…40 + IMP-41…48 appended)

**Before release:** second-admin path (IMP-09), version-window fix (IMP-41), secrets rotation (IMP-35), backfill scope guard (IMP-14), de go-live gate (IMP-43), deactivate reason + session kill (IMP-01).
**Next sprint:** OpenAPI errors + /r/* (IMP-32), readiness drawer (IMP-03), sync outbox + diff DTO (IMP-25), health fix-it console (IMP-17), audit labels/search (IMP-16), bundle caching (IMP-36).
**Backlog:** command palette (IMP-39), disposable QA tenants + flyway-migrate CI job (IMP-40/41), snapshot eager materialization (IMP-46), delivery allowlist surfacing (IMP-47).

## What moved from untested to tested

Mutating happy paths wave-wide (previously negative-only), DB assertions per mutation, idempotency replays (tech create, job create, delivery), stale-version 409s, tenant 404s under Wave B namespace, conflict resolution lifecycle (USE_SERVER → complete → publish), delivery send attempt (allowlist-blocked, characterized), job cancel/reschedule/reject, staff transfer A→B→A, template clone (API + UI Duplicate), real bulk-approve (fr ITEM 34 in AUDIT.1; de dry-run 34 in AUDIT.2), UI mark-all-read executed, settings page captured, health Fix-link pattern captured, 5k-row performance, two-session concurrency, coverage baselines (JaCoCo + lcov in CI).

## Still unprovable in this environment

- Clean-install replay on a scratch DB (no CREATE SCHEMA privilege, no Docker, no root creds) — CI boot-twice substitutes.
- Screen-reader pass (no SR tooling; canvas-rendered Flutter web).
- Signature undo/clear + draw-markup **as UI gestures** (API paths proven; canvas coordinate interaction not executed).
- SQL query-count/N+1 live profiling (needs restart with logging; mitigated by constant-query test evidence + 5k timings). Closed since CERT.1: per-item machine generate (GAP-A3, FIX.4 `6013473c`, live LibreTranslate proof) and delivery readiness surfacing (IMP-47, FIX.4 `c9abd248`); the delivery *success* path still needs a configured allowlist entry in the environment (integration-pinned in `DeliveryReadinessTest`). Platform template **approve** happy path proven end-to-end in FIX.2 (V-TPL-05…07).
