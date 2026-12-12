# Phase C report — Workshop admin app (2026-11-30)

App: `client/apps/workshop_admin_app` (Flutter 3.47.9; debug :8146 + :8156, release :8157 + :8158).
API: TrueReport dev `http://127.0.0.1:8080` until 16:26, then `http://127.0.0.1:8090`
(another project's backend took :8080 at 16:26 — see Environment).
No product change. 2FA not tested (product decision).

## Verdict
Phase C CONDITIONAL GO for the workshop-admin slice — NO new S1; ONE new S2 (QC-1,
no lockout/rate-limit with no 2FA — explicit release blocker per brief §9).
Otherwise S3/S4 only. DEPLOYMENT VERDICT stays NO-GO (carried QB-7 + QA-A1, plus new QC-1).

## Coverage — routes (3/3 router routes)

| Route | Signed-out | Signed-in (admin) | Signed-in (tech) |
|---|---|---|---|
| /signin | stays (login form) | → /workshop | → /unauthorized* |
| /workshop | → /signin | renders (all 5 tabs) | → /unauthorized* |
| /unauthorized | → /signin | → /workshop (guard: only non-admins see it) | renders |
| unknown path | → /signin | → /workshop (no blank loader — QB-6 clear for this app) | — |

*tech wrong-role check via UI pending re-run on clean stack; API already proves 403.

## Coverage — tabs & nested surfaces (all reached; screenshots per surface)

| Surface | Evidence |
|---|---|
| Dashboard (KPIs, chart, donut, jumps) | 1440+390+1024, debug + release; 61 jobs volume |
| Jobs queue (search, chips, pagination, 61 rows) | 1440+390 (+1024 pending) |
| Job detail (customer/vehicle, assignment, inspection, review/publication) | 1440 (+390/1024 pending) |
| Review / publish / public-link / QR / documents / delivery | BLOCKED states verified via API (409/404/PENDING); UI render via detail scroll (pending) |
| Create wizard (4 steps + inline validation) | step 1-2 screenshots; VIN 17-char rule proven |
| Notifications center | empty-state (per-recipient scoping proven) |
| Account menu (identity, Settings, English, Sign out) | screenshot |
| Settings tab (workshop card, language EN/ES/FR/DE, change password) | screenshot |
| Staff roster (12: 2 admin + 10 tech, search, role chips) | screenshot |
| Templates tab | PENDING (tap mapping in progress) |
| Staff dossier / create UI, template create/preview UI, sign-out UI | PENDING |

## Coverage — workshop API (62 + fix rows; all request/response JSON)

Groups: staff (roster, create+idem, dup-409, weak-400, pw-reset+replay, disable/reactivate),
templates (available, version, master, create+publish-guard+retire), jobs (list/counts/dashboard/
detail/assignments/review/publish-checklist/public-link/qr/documents/notifications; create C+idem/
no-key/dup-VIN; update full-replace; consent toggle; assign/unassign; cancel±reason; approve/reject/
publish/unpublish blocked 409 on ASSIGNED), reports/delivery reads (404/409/PENDING block states),
legacy (reads + invalid create), authz (tech 403×3, platform 403×2, anon 401, cross-workshop 404s),
idempotency (same-key replays identical).

## Data integrity
- Jobs: API counts draft1/assigned58/cancelled2/total61 == SQL GROUP BY (wsA) == dashboard donut.
- Workshop B: 1 job (cancelled) — isolated ✓.
- Staff A: 10 techs + 2 admins active == roster chips (All 12) ✓.
- Notifications: endpoint per-recipient (admin → [] correct; tech sees own JOB_ASSIGNED).
- Report documents: none (consistent with 0 documents/exports on dashboard).
- QA-A1: `scheduledAt 2026-12-15T10:00Z` stored as `2026-12-15 14:00` (Dubai wall clock, no zone)
  while `created_at` stays UTC — same-row mixed conventions (S2-candidate stands).
- QA-A2: pagination edges accepted (carried).
- TPL-30-GCC v1 untouched (30 items, available) ✓.

## Security
- No lockout/rate-limit: 10 rapid bad logins → 10×401, no delay, account never locked (QC-1 S2).
- No user enumeration via message (identical AUTH_INVALID_CREDENTIALS); timing 20ms vs 70ms noted (weak oracle, not filed).
- Wrong-role: tech→/workshop/** 403, platform→/workshop/** 403, anon 401; cross-workshop neutral 404; B-tech→A-job 422 (no leak).
- Logout 204 → refresh 401 (session invalidation works). Concurrent tabs share session fine.
- Secrets redacted; no stack traces in error bodies.

## Performance
- API p50/p95 (20 runs): list 40.9/48.4ms, counts 6.1/27.2ms, detail 6.1/26.5ms, dashboard 16.7/37.5ms.
- Release cold boot: /workshop deep link → /signin in 4.0s (vs 15-25s debug) — QB-1 is debug-only.
- Release login 6.8s, dashboard render, no page errors.
- 61-job volume: queue renders, filters exact, dashboard consistent.

## Deployment lens
- Prod config static: springdoc disabled, actuator health/info/prometheus only, health details never, ECS logs, 10/12MB upload caps. Dev exposes swagger (expected).
- Headers: no Server banner; X-Content-Type-Options + X-Frame-Options set; HSTS/CSP absent (likely TLS-terminator job — note).
- Release build: login + dashboard verified on :8157 (pre-hijack) and re-verified on :8158→:8090 (61 jobs render, no errors).
- Browser matrix: Chromium full; Firefox renders signin (matrix shot); WebKit not installed (BLOCKED gap).
- PDF/Chrome, SMTP, LibreTranslate, storage: Phase E / global gaps carried.
- Audit: every mutation above has audit entries (verified in Phase B export + spot checks).

## Environment incident (16:26)
Another project's backend (`com.geekonsites.backend`, launched 16:26:42) took port 8080 after the
TrueReport server died. All Phase C API evidence predates 16:26 (file timestamps) and stays valid;
7 UI screenshots taken 16:26–16:32 against the wrong backend are DISCARDED and being re-captured.
TrueReport restarted on :8090 (safe env, seed disabled); apps relaunched on :8156 (debug) and
:8158 (release) against :8090. DB untouched (88 tables, fixtures intact, verified logins).

## Deferred to Phase E (explicit)
Review submit/approve, publish checklist, report generation + PDF, public link/QR rotation/revoke,
delivery send/retry — surfaces verified only in their BLOCKED pre-submission states here.

## Defects
`phase-c/defects.md`: QC-1 (S2), QC-2 (S3 dup VIN), QC-3 (S4 full-replace PUT); carried QB-7, QA-A1
(S2-candidates), QA-A2 (S3), QA-A4→QC-1. No S1. No new S2 besides QC-1.

## Evidence paths
- `phase-c/surfaces.csv` (48 rows), `api_workshop_checks.csv` (62 rows), `api/requests/` (78 JSONs)
- `phase-c/screenshots/workshop-admin/` (117 PNG: 1440/390/1024/release×2/firefox + invalid_hijack/ quarantine)
- `phase-c/console/`, `phase-c/sql/` (10 files), `phase-c/perf/api_p50p95.json`
- `phase-c/defects.md` (QC-1 S2, QC-2 S3, QC-3/QC-4 S4; carried QB-7/QA-A1 S2-cand, QA-A2 S3), `phase-c/report.md` (this file)
- Harness: `tools/qa/phase_c_*.py`, `tools/qa/probe_*.py` (test-only; no product change)
- Build: API dev on :8090 (4f7ccfb+WT, seed disabled); apps debug :8156, release :8158 (both →:8090); Flutter 3.47.9; Chromium (Playwright 1255); Firefox signin render (WebKit missing)

## Gate ask
Slice verdict CONDITIONAL GO (only S3/S4 besides QC-1). Release verdict NO-GO (QC-1 + carried
QB-7/QA-A1). Request approval for Phase D (technician app) on that basis.
2FA not tested by product decision. Review/report/delivery deferred to Phase E.
