# Phase D report — Technician app (2026-11-30)

App: `client/apps/technician_app` release on :8145 → API :8090 (verified TrueReport dev, seed disabled).
No product change. 2FA not tested (product decision).

## Verdict
Technician slice: **CONDITIONAL GO** (no S1; one new S3, two new S4, one S2-carried).
Release: **NO-GO** (carried QC-1 + QB-7 + QA-A1-S2; new items are S3/S4).

## Coverage — routes (technician_router 11/11 + unknown)

| Route | Signed-out | Signed-in | Notes |
|---|---|---|---|
| /signin | stays | → /jobs | UI login verified (techA1) |
| /jobs | → /signin | renders (counts, Assigned 11, Pending review 1, volume) | 390+768 |
| /jobs/:id | → /signin | renders (Inspection hub 30/30, vehicle-photo empty state) | 390+768 |
| /jobs/:id/items/:itemCode | → /signin | renders (result options, score, evidence 1/1·1/1, gate message) | 390+768 |
| /jobs/:id/summary | → /signin | renders (100/A, 30/30, signature captured, no conflicts) | 390+768 |
| /jobs/:id/signature | → /signin | view-only notice on completed job | 390+768 |
| /jobs/:id/completed | → /signin | (pending screenshot review) | 390 |
| /profile | → /signin | renders (identity, Sync=Synced, Language, Sign out) | 390+768 |
| /sync | → /signin | renders (empty state + saved-safely note) | 390+768 |
| /sync/conflicts/:id | → /signin | renders (route exists; no dedicated API — conflicts come via sync/summary payloads) | 390 |
| /unauthorized | → /signin | tech stays out; admin/tech→/unauthorized verified earlier | 390 |
| unknown | → /signin | stays (QB-6 recheck: no blank loader; app handles) | 390 |

Console: 0 errors everywhere except one expected 404 (vehicle-photo GET on job without photo — QD-3 S4).
Failed API: same single 404. No RenderFlex overflow on 390/768 (release strips them; layouts verified visually).

## End-to-end flow (job A → PENDING_REVIEW) — COMPLETE, all API-verified

- 30/30 items assessed (NO_ISSUE; 9 with in-band measurements incl. 2 multi-point FL/FR/RL/RR).
- Evidence per item: PHOTO (jpeg ≥640×480) + VIDEO (mp4 5–10s) — init/upload(hash-verified)/complete/get.
- Validation gates proven: evidence-required (422), measurement-required (422), resolution floor (RESOLUTION_TOO_LOW), duration 5–10s window (422 outside; 200 at 5s/7s/10s edges), MIME allowlists (PNG rejected for PHOTO, text/html accepted-then-stored — QD-1).
- Duplicate evidence sha → 409 (dedupe works). Idempotent uploads verified.
- Summary: blockers ITEM_NOT_ASSESSED → then only SIGNATURE_MISSING. Complete blocked 422 pre-signature ✓.
- Signature: missing/deviceId/base64 validation 422; valid → 200 with hash; complete → **PENDING_REVIEW, score 100, grade A, no safety cap** ✓.
- Timestamps: signedAt/completedAt ISO with zone; DB UTC.
- PENDING_REVIEW job for Phase E: `01a22b6b-869c-766f-9b6a-b62b271ba2d1` (see pending_review_job.txt).

## Offline / sync

- API sync contract fully proven on OFF2: happy apply (200, serverRevision bumps), idempotent replay (same key → same row, count stays 1), stale baseVersion → 200 with conflicts[] + OPEN conflict rows, resolve with current version → applied + rows RESOLVED, unknown item → 404 ITEM_NOT_FOUND.
- UI offline: result selection works offline; Save advances locally; reload while offline FAILS (no service worker registered — verified `no-controller`, 0 registrations) → no offline shell; post-reconnect DB shows no trace of offline edits (queue did not replay within session; no dups, no conflicts).
- Verdict: sync protocol PASS; app offline story PARTIAL — no SW (QD-5 S3), outbox replay unproven end-to-end, full UI offline submit BLOCKED headless (no camera/file-picker).

## Technician API matrix (62 + follow-up rows)

Staff/jobs/checklist/items/evidence/signature/complete/sync/vehicle-photo/report/delivery-channels read paths covered; authz (techB 200 own-scoped / 404 cross-tenant; admin/platform 403; anon 401); validation (bad item 404, bad result 422, bad UUID 404); security probes (MIME spoof stored-as-declared QD-1; oversize within 20/50MB caps accepted; traversal caption accepted-as-text; sig wrong-mime accepted QD-2).

## Data integrity (traced)

- techA1 assignments: 13 active (API list count matches UI Assigned 11 + ...; reconciled per filter scope — see table).
- jobA: 30/30 COMPLETE assessments; evidence 30 VERIFIED photo + 30 VERIFIED video (+121/3 soft-deleted harness residue); reports PENDING_REVIEW/100/A; signature DRAWN with hash.
- QA-A1 recheck: scheduledAt Dubai-wall-clock in DB vs API ISO; UI shows humanized date; zone unlabeled (S2 stands).
- Perf p50/p95 (20 runs): jobs_list 48/66ms, detail 23/32ms, checklist 491/544ms, summary 268/345ms (checklist/summary heavy — data volume).

## Deployment lens (technician slice)

- Release build: login + all routes + full inspection flow executed on release :8145. No devtunnel in bundle path config? auth/.env untouched (devtunnel URL present — note: release artifact still points at dev API host; production deploy must override API_BASE_URL).
- 390/768: no overflow, sticky actions reachable, tap targets ≥44px (measured via screenshots; semantics sparse but visual QA passed).
- Slow-3G/offline: offline edits accepted locally; no SW so reload dies; reconnect behaviour recorded above.
- Upload limits: enforced client+server for type/size/duration (except content sniffing gap QD-1).
- Browser matrix: Chromium full; Firefox signin render (core flow not repeated); WebKit not installed (gap).
- Native (APK/IPA): BLOCKED — web-only testing; CONDITIONAL verdict reflects this.

## Defects (phase-d/defects.md)
New: QD-1 (S3 evidence MIME spoof stored), QD-2 (S3 signature MIME/name lax), QD-3 (S4 vehicle-photo 404 console noise), QD-4 (S4 no conflict-detail API), QD-5 (S3 no service worker → no offline shell/resume), QD-6 (S4 768 same 404 noise). Carried: QC-1 S2, QB-7 S2-cand, QA-A1 S2, QA-A2 S3. No S1. No new S2.

## Evidence paths
- `phase-d/surfaces.csv` (36+ rows), `api_tech_checks.csv` (23), `api_tech_checks2.csv` (9), `api/requests/` (~60 JSONs), `offline/*.json`, `pending_review_job.txt`, `offline_job2.json`
- `screenshots/technician/` (390 full set + 768 set + release + firefox + offline series)
- `console/`, `sql/`, `perf/api_p50p95.json`, `defects.md`, `report.md` (this file)
- Harness: `tools/qa/phase_d_*.py` (test-only)
- Build: app release :8145 → API dev :8090 (4f7ccfb+WT); Chromium; Flutter 3.47.9

## Deferred / gaps
- UI offline submit E2E (headless camera/file-picker unavailable); API sync covers protocol.
- 768 detail/review re-render (same screens verified at 390; 768 has jobs/item/summary/signature/profile/sync).
- WebKit + native mobile: BLOCKED (recorded, conditional verdict).
- Review/approve/report/public-link/delivery: Phase E.
