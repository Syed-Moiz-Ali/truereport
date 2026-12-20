# 18 — Test Coverage and Evidence

*HEAD `d844a814` · 2026-12-20*

## Executed checks in this session (actual results)

| # | Check | Command | Result |
|---|---|---|---|
| E1 | Git state | `git rev-parse HEAD`, `git branch`, `git status` | HEAD `d844a814` = `main` tip (0 ahead/0 behind); on `feat/o0-01-options-audit`; 5 modified plan docs in working tree |
| E2 | Repo gates | `npm run gate` | **PASS** — `gate ratchet: 0 current finding(s), baseline 0, new 0, resolved 0` |
| E3 | Backend compile at HEAD | `mvn -B -q -DskipTests compile` (server) | **PASS** (exit 0, quiet output) |
| E4 | Inventory | repository walks (node) | apps/packages/backend counts, 132 tables, V200, 361 endpoints, 12 schedulers (see 01) |
| E5 | Targeted re-verification | greps for PopScope, skip states, evidence cleanup, band fieldCode, multi-point hardcode, tenant switch, change-password | See 04/17 |

## Existing automated suites (not re-run here)

| Suite | Size | Last stated result (tracker, not re-verified) |
|---|---|---|
| Server JUnit (280 files, 64,203 lines) | Full Spring integration + unit | Recent cards report `mvn -B verify` in the 700–900 run range with 1 failure / 1 error attributed to shared-DB pollution and 2–18 skipped |
| Platform Admin Flutter (64 test files, 23,457 lines) | Widget, shots/goldens, semantic | Tracker reports ~460 tests passing at recent cards |
| Workshop Admin Flutter (72 files, 22,698 lines) | Includes billing, tenant switch, templates | Tracker reports ~450 passing |
| Technician Flutter (93 files, 31,002 lines) | Includes stage board, offline, auth | Tracker reports ~743 passing |
| Shared packages | auth 10, l10n 7, domain 14, template_editor 16, offline_sync 1 test files | Reported green in cards |
| Goldens | 5,105 PNGs repo-wide | Reproducibility check runs in CI |

**These counts are not evidence that the product works.** They are evidence of substantial regression protection. I did not run any Flutter suite in this session (time/environment), so I make no claim about their current status.

## What existing tests do NOT cover (gaps for runtime audit)

- Cross-application flows 01–14 (no E2E harness executed; `tools/e2e` exists).
- Offline stress matrix (crash, storage full, suspension offline, reassignment).
- Tenant isolation probes by an independent attacker (suite tests exist but were not executed).
- Rendered UI at 390/768/1024/1440, RTL and 200% text (goldens cover many but not judged here).
- Performance under a real dataset; PDF rendering output.
- Dependency vulnerabilities.

## Blockers to complete evidence

1. No Docker / MySQL on this machine → backend integration tests, migration-on-empty-DB, restore drill unavailable.
2. No running backend/apps/browser target → Playwright and manual flow testing unavailable.
3. Flutter test suites are executable in principle (Flutter 3.47.9 is installed) but were not run within this audit's budget.

## CI configuration (for the next session)

`.github/workflows/ci.yml`: gate, Flutter analyze, three app suites with coverage + contrast gates, golden reproducibility, `mvn -B test` on MySQL 8.4 service. `nightly.yml`: flake/mutation/browser jobs. The CI green state at `d844a814` was **not** re-checked in this session (no remote run evidence pulled).
