# FINDINGS — AUDIT.1 consolidated

Severity: S0 data-loss/security, S1 broken core flow, S2 wrong data/broken flow with workaround, S3 cosmetic/robustness. Evidence paths under docs/qa/audit-2026-12/evidence/ unless noted FULLFLOW.

## New findings

### A-FF-01 [S3] api-docs — Public `/r/*` report endpoints missing from OpenAPI — **FIXED in FIX.2 (`0873c487`; see audit2/FIX2-VERIFY.md)**
PublicReportController (`/r/{token}`, `/pdf`, `/photo/*`, `/video/*`, `/vehicle-photo`, `/r/unavailable`) has no operations in /v3/api-docs (252 documented vs 259 code routes incl. these 7). Any API consumer generating clients from the spec cannot discover the customer-facing surface. Fix: document or explicitly exclude with rationale. Effort S.

### A-FF-02 [S2] api-docs — Zero error responses documented (all 252 ops declare only 200/204) — **FIXED in FIX.2 (`0873c487`; see audit2/FIX2-VERIFY.md)**
Q1/Q2: declared non-2xx codes across all operations = {}. Clients cannot know 401/403/404/409/422 envelopes from the contract (also no per-op security; global bearerAuth only, permitAll endpoints indistinguishable). Evidence: evidence/Q1/flags.json, API-MATRIX.md. Fix: add shared error responses + per-op security. Effort M.

### A-FF-03 [S2] translations - Empty-body backfill enqueues 11,551 jobs — **FIXED in FIX.1 (`d25bbf9f`, empty scope → 400; see audit2/FIX1-VERIFY.md)**
`POST /platform/i18n/content/backfill {}` (run 1) -> `{enqueued:11551, skipped:9197, languages:[es,fr,de,ar], entityTypes:[all]}`. Defaults are maximally broad; a malformed/empty request triggers mass job creation. Evidence: evidence/Q2/cases.jsonl (run1 superseded by rerun with SKIPPED guard). Fix: require explicit languages/entityTypes (400 on empty). Effort S.

### A-FF-04 [S2] error-envelope - guide-images malformed body returns 500 with non-standard envelope — **FIXED in FIX.3 (`b48e24cd`; see audit2/FIX3-VERIFY.md)**
`POST /platform/master/guide-images {}` -> 500 `{timestamp,status,error,path}` (Spring default) while the rest of the API uses the RFC7807-style envelope `{type,title,status,detail,code,messageKey}`. Evidence: evidence/Q2/cases.jsonl malformed guide-images. Fix: validate + map to standard envelope. Effort S.

### A-FF-05 [S2] workshops - Deactivate accepts empty reason — **FIXED in FIX.1 (`eaf6ebec`, reason required + disabled sign-in 403; see audit2/FIX1-VERIFY.md)**
Driver malformed case `POST /platform/workshops/{WorkshopA}/deactivate {}` -> 200 DISABLED (then reactivated by paired case). Reason is optional in schema; UI collects a reason but API does not enforce. Same pattern risk on staff disable (reason optional). Evidence: evidence/Q2/cases.jsonl. Fix: require non-blank reason (min length) for deactivate/disable. Effort S.

### A-FF-06 [S3] consistency — Unknown-id handling differs by endpoint family
config-health/{entityType} unknown -> 200 `{healthy:true,checks:[]}`; languages/{code}/apps unknown -> 200 zero-filled coverage; backlog/readiness/impact unknown -> 422. Evidence: evidence/Q2/cases.jsonl unknown-id. Fix: standardise 404 for unknown entities. Effort S.

### A-FF-07 [S3] pagination — technician notifications/paged accepts page=-1&size=101
Returns 200 with first page; other paged endpoints correctly 400/422. Evidence: evidence/Q2/cases.jsonl bad-pagination. Fix: shared pagination validation. Effort S.

### A-FF-08 [S3] platform/items UI — Three identical “In review” filter chips
Visible at 1440 and 390 (evidence/Q3/platform_items_390.png). Fix: dedupe status filters. Effort S.

### A-FF-09 [S3] responsive — 390px clipping (range control, items tabs, workshop job chips)
Dashboard range “30D” clipped to “3…”; Items tabs cut (“Inspection Te…”); workshop jobs status row clips “Approved”. Evidence: evidence/Q3/platform_dashboard_390.png, platform_items_390.png, workshop_jobs_390.png. Fix: horizontal scroll/wrap. Effort S.

### A-FF-10 [S1] security hygiene - Live dev secrets committed in run-backend.ps1 (lines 4-8) — **FIXED in FIX.1 (`1956a20d`, rotated to gitignored server/.env.local with key-ring decrypt; old values revoked, still in git history — filter-repo purge needs explicit approval; see audit2/FIX1-VERIFY.md)**
DB password, JWT signing secret, app encryption key and seed password are plaintext assignments in a tracked file (values not reproduced here). Anyone with the repo can forge dev JWTs / decrypt dev data; risk if values are reused anywhere shared. Fix: move to untracked env file, rotate JWT/encryption keys. Effort S (rotate = M with redeploy).

### A-FF-11 [S3] performance/noise — i18n bundle fetched 5× per desktop page load
Traced on platform Workshops and workshop Jobs loads: manifest ×1, bundle ×5, then data calls. Evidence: TRACEABILITY.md traces. Fix: cache/dedupe bundle provider per session. Effort M.

### A-FF-12 [S3] platform tests — 3 l10n bundle-parity tests fail on current working tree
Baseline: platform flutter 349 pass / 3 fail (bundle_parity). Working tree contains backend-runtime-generated i18n modifications (server resources rewritten at runtime with English fallbacks), which the parity tests read. Root smell: running server mutates tracked resource files. Evidence: PROGRESS Q0 baseline. Fix: generate to build dir / commit regenerated bundles intentionally. Effort M.

### A-FF-13 [S3] traceability — Item edit shows derived spec, not authored standardSpec
Published item edit displays “0–20 MM” (derived from bands) in place of the authored Standard Spec text stored server-side (FULLFLOW P1.2 screenshot + Q1 drift). Users cannot see/edit the real spec in that field. Fix: label derived value as derived. Effort S.

## Known defects — re-verification status (still open unless noted)

| ID | Status in AUDIT.1 | Note |
|---|---|---|
| D-FF-01 disabled-workshop sign-in | STILL OPEN (by FULLFLOW evidence; e2e.admin login not re-executed post-cleanup-disable in AUDIT.1) | Platform list Q3 shows E2E-Workshop Disabled correctly |
| D-FF-02 template approve unreachable | STILL OPEN | Maker-checker code path unchanged; E2E-TPL retired in FULLFLOW cleanup, not re-created |
| D-FF-03 minVideos hardcoded ≥1 | STILL OPEN | Code: requirements() default videos=1 (FULLFLOW) |
| D-FF-04 gate reveals one group/attempt | STILL OPEN | FULLFLOW E4 sequence; Q1 confirms gate messages |
| D-FF-05 create-time translations dropped | STILL OPEN | Q3 Arabic board: E2E-Category stays English |
| D-FF-06 code-only language dict | STILL OPEN | Q2/Q3: fa picker shows “fa / LTR” |
| D-FF-07 pre-submission counts 0 | STILL OPEN | FULLFLOW E15; submitted counts correct in Q3 job record |
| D-FF-08 audit search by reference | STILL OPEN | FULLFLOW E18 sweep |
| D-FF-09 doc-type auto-code | STILL OPEN | FULLFLOW P1.6 (422 CODE_REQUIRED) |
| D-FF-10 category undeletable after item retire | STILL OPEN | E2E-CAT still ACTIVE (Q3 workshops list/categories) |
| D-FF-11 sync last-write-wins | STILL OPEN, corroborated | platform_sync_conflicts = 0 rows in DB (Q7) |
| D-FF-12 localhost public URL | STILL OPEN | Q2 accidental reactivation returned localhost URL (revoked again in Q6) |
| D-FF-13 completed-board item tap | STILL OPEN (observed FULLFLOW) | Summary path works (Q3) |
| D-B3 VIN+odometer hidden requirement | RE-VERIFIED | AUDIT job creates: fake VIN 422 VIN_INVALID; transmission/fuel also required 422 when omitted |
| D-A3 Tyre Add-band crash | NOT RE-EXECUTED (avoided by design) | Still open per prior evidence |
| D-C1 multi-point save | NOT RE-EXECUTED (avoided) | Still open per prior evidence |
| D-C2 offline sync | NOT RE-EXECUTED (online-only wave) | Sync screen 0/0/0; still open per prior evidence |

## Positive evidence (no finding)

AuthZ boundaries (403 wrong-role ×228 in Q2), tenant isolation 404s, refresh rotation + reuse rejection, idempotency replay (same user), stale-version 409, pagination rejection (except A-FF-07), error envelopes readable (except A-FF-04), no stack traces/JWT/passwords in 817 sampled responses (hygiene scan: sql_like=6 are benign label substrings, manually spot-checked class), DB invariants clean (0 orphans), perf all p95 <250ms, gates 0, workshop/tech suites full pass, mvn test pass.
