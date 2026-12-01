# Phase B report — Platform admin app (2026-11-30)

App: `client/apps/platform_admin_app` (Flutter 3.47.9 debug, port 8147).
API: `http://localhost:8080` (dev, seed disabled). No product change. 2FA not tested (product decision).

## Verdict
Phase B CONDITIONAL PASS — no S1/S2 open. 8 findings (4×S3: QB-1 perf, QB-5 validation, QB-6 error-handling, QB-7 definitions; plus QB-4 contract confirm; 3×S4: QB-2, QB-3, QB-8). Full verdict pending Phases C–F.

## Coverage — routes (41/41 brief matrix)

| State | Routes | PASS | FAIL | BLOCKED |
|---|---|---|---|---|
| Signed-out 1440 (deep link, expect /signin) | 41 | 41 | 0 | 0 |
| Signed-in 1440 (screen / expected redirect) | 41 | 41 | 0 | 0 |
| Signed-in 390 (render check) | 41 | 41 rendered* | 0 | 0 |
| Signed-in 1024 (dashboard, workshops, checklist items, audit log) | 4 | 4 | 0 | 0 |

*Unknown route renders indefinite blank loader (QB-6 S3); bogus workshop ID renders scoped error card (S4 note).
Signed-out: all 41 land on /signin (8–25s cold debug boot; 0 console errors; 0 failed API calls).
Signed-in: all redirects match the brief table, including `/configuration/transitions → /profile`
(flag-gated, flag off by default — verified in `platform_features.dart`), legacy `/master-library*`,
`/config-health`, `/document-types`, `/languages`, `/data-catalogues`, `/equipment`, `/settings*`
aliases, and `?tab=` query preservation. Post-login landing is /workshops (QB-2 S4).

Primary actions exercised: UI login → workshops list/search/filter chips → workshop detail
(overview/staff/activity) → UI create workshop E via form (fill + submit → detail `?tab=staff`,
verified via API, then deactivated) → checklist items/categories/option-sets tabs + search →
health → translations review desk → document types → languages → audit log (103 events, filters,
CSV+JSON export) → profile. All mutations also covered per-endpoint via API below.

## Coverage — platform API groups (105 calls, request/response JSON each)

| Group | Tested | 2xx | 4xx (expected) | Notes |
|---|---|---|---|---|
| auth (no 2FA) | 5 | 200/204 | 400/401 | requiresTwoFactor=false confirmed |
| platform hierarchy/workshops/users | 22 | 200/201 | 400/409 | LAST_WORKSHOP_ADMIN 409 verified; idempotent replays |
| master data | 24 | 200/201 | 404/409/422 | set-create/set-retire/status-create always 422 by design (QB-4) |
| documents/dashboard/overview | 8 | 200/201 | — | reorder + retire verified |
| i18n | 14 | 200 | 400/422 | lang param required; approve flow 200 |
| governance/seed/reference | 12 | 200/201 | 404/409/422 | maker-checker 409; seed rerun created=0 |
| negative authz | 5 | 0 | 403×5 | cross-role denied throughout |
| misc (timestamps, exports, invalid language) | 6 | 200 | 422 | — |

Status mix: 200×66, 201×3, 204×1, 400×11, 401×1, 403×5, 404×2, 409×9, 422×7.

## Data integrity (traced screen → endpoint → SQL)

- Workshops 3 active (3/4 incl. disabled): dashboard KPI + list vs overview/workshops API vs `workshops_by_status` — YES.
- Technicians 5, admins 4: dashboard + detail vs overview.staff vs memberships — YES.
- Jobs active 2, created-today 2: job-flow chart vs dashboard API vs `platform_jobs` DRAFT+ASSIGNED — YES.
- Checklist 6/30/1: health + items screens vs config-health/master lists vs platform_* tables — YES.
- Health 6 checks / 1 issue (TRANSLATIONS): screen + banner "1" vs config-health API — YES.
- overview.issues=5 vs health 1: DIFFERENT DEFINITIONS (QB-7) — namespaces-missing vs failing-checks.
- Review desk "5 pending" vs "Approve all 3": 5 PENDING, 2 safety-blocked, 3 bulk-approvable (QB-8, by design).
- Audit 103 events: screen count vs export vs table — YES.
- QA-A1: three unlabeled tz conventions (entities UTC, dashboard UTC+4, audit IST). QA-A2: pagination edges accepted.

## Security (slice)
5/5 negative-authz probes 403; no cross-role data in any screenshot; secrets redacted; no stack traces.

## Performance
Cold deep-link redirect 8–25s (debug, QB-1). Warm render ~8s (debug). Release numbers pending.

## Environment / blockers / gaps
API + app UP all phase; no seeder; no product change. Harness residue recorded in defects.md
(draft version on ENG-OIL-01, retired QA-V-001, disabled dupes D + E with 0 members,
transferred admin C1→A, 2nd admin C2 in C, lifecycle/2FA techs). HAR per route not captured
(driver OOM; network covered via failed-request capture + 120 API JSONs). Semantics deep audit
limited (gesture-gated in Flutter web); keyboard Tab/Enter proven on login + workshop form.

## Defects
`phase-b/defects.md`: QB-1…QB-8 + QA-A1/A2 updates. No S1/S2 open.

## Evidence paths
- `phase-b/routes.csv` (82 rows: 41 OUT + 41 IN @1440)
- `phase-b/api_platform_checks.csv` (105 rows) + `phase-b/api/requests/` (~120 JSONs)
- `phase-b/screenshots/platform-admin/` (~213 PNG: 1440+390 per route, 1024 ×4, action shots)
- `phase-b/console/` (per-route logs), `phase-b/har/` (legacy), `phase-b/sql/`
- `phase-b/defects.md`, `phase-b/actions.json`, `storage_state.json` (redacted session)
- Harness: `tools/qa/phase_b_*.py`, `probe_*.py`, `maker_checker.py`, `approve_unit.py`, `qb8.py`
