# TEST-PLAN — AUDIT.2 units and acceptance criteria

Executed 2026-12-13 on clean tree @ 431bf26c. Namespace `A2-` for all created objects; cleanup retire/disable/revoke at end of Wave B (leftovers recorded in EXECUTION/GAPS).

| ID | Unit | Acceptance criterion | Wave |
|---|---|---|---|
| A1 | JaCoCo per-package/controller % in COVERAGE.md | `mvn -B test` BUILD SUCCESS + jacoco.xml parsed; CI upload step present | A |
| A2 | Flutter --coverage per app | lcov parsed per app (lib/ DA lines) | A |
| A3 | Baseline numbers recorded | COVERAGE.md cites server LINE/BRANCH + 3 app % | A |
| B1 | Enumerate all mutating ops by domain | 252 ops grouped in ENDPOINTS.md | B |
| B2 | Happy path + DB before/after per mutation | SQL row/status change recorded per case (B-cases*.jsonl) | B |
| B3 | Idempotency replay / stale version 409 / tenant 404 / validation 422 per applicable op | Cases B-ST-02, B-JOBA-ASSIGN-STALE, B-JOBA-TENANT, B-* validation rows | B |
| B4 | Specific writable ops end-to-end (workshops→sync) | Lifecycle cases B-WS/B-ST/B-CAT/B-OPT/B-ITM/B-TPL/B-WTPL/B-DOC/B-LANG/B-TR/B-JOBA/B-TEC/B-CONF/B-DEL | B |
| B5 | ENDPOINTS.md complete 252 rows + undocumented /r/* | Generated from openapi + Q2 + Wave B | B |
| C1 | Unexecuted UI branches | Screenshots in evidence/audit2/C_*.png; blocked items documented | C |
| C2 | UI branches DB-asserted | API/DB counterparts in Wave B cases | C |
| D1 | A11Y per screen | A11Y.md (labels scan, focus, contrast computed, targets) | D |
| D2 | I18N EN/AR/ES/FR walk | I18N.md + bundle diff counts per client/lang | D |
| D3 | Large data 5k jobs/audit | Timings before/after seeding; cleanup verified | D |
| D4 | Two-session concurrency | Same-item saves from 2 sessions; DB final state asserted | D |
| D5 | Resilience (abort/500/double-submit/back) | Double-submit idempotent PASS; abort skeleton recorded; server-kill NOT RUN (documented) | D |
| E1 | Scratch schema creation | BLOCKED exact error (1044) documented | E |
| E2 | Migration replay | BLOCKED locally; CI fresh-container boot-twice cited | E |
| E3 | Seed idempotency ×2 boots | CI boot_once×2 + local seed endpoint created0/skipped66 | E |
| F1 | OBS entry per screen (35) + per API group (17) | OBSERVATIONS.md complete checklist per surface | F |
| G1 | FINDINGS new-only | A2-NEW-01… in FINDINGS.md | G |
| G2 | GAPS merged OPEN/FIXED | GAPS.md | G |
| G3 | IMP-41+ appended (no renumber) | AUDIT.1 IMPROVEMENTS.md §10 | G |
| G4 | EXECUTIVE verdict + numbers + plan | EXECUTIVE.md | G |
