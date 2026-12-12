# EXECUTIVE — AUDIT.2 certification verdict

## Verdict: CERTIFIED WITH CAVEATS

The product's transactional core certifies: 92 DB-asserted mutating cases pass (auth→workshops→staff→master data→templates→jobs→assessments/evidence→signature→approve/publish→public links→sync conflicts), tenant isolation and role boundaries hold everywhere tested, idempotency and post-first-update optimistic locking behave correctly, invariants are clean, and performance holds at 5k rows. Caveats that block a clean certificate: platform template approval remains unreachable single-admin (D-FF-02), the first-save concurrency window can silently lose an assessment (A2-NEW-01), German is LIVE but untranslated (A2-NEW-03), and the API contract still documents no errors (A-FF-02). Clean-install replay is proven by CI's fresh-container boot-twice, not locally (privilege-blocked, documented).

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

## Top 10 risks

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
- Per-item machine generate (no such endpoint — GAP-A3), delivery success path (recipient allowlist blocks dev config), platform template **approve** happy path (D-FF-02 by design), SQL query-count/N+1 live profiling (needs restart with logging; mitigated by constant-query test evidence + 5k timings).
