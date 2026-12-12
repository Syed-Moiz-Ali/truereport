# Defects — Phase D (technician app, 2026-11-30)

No product code changed. 2FA not tested (product decision). Harness + evidence only.
API host for this phase: **http://127.0.0.1:8090** (verified TrueReport dev, seed disabled).

## Release blocker board (carried + new)

| ID | Sev | Area | Status | Owner decision needed |
|---|---|---|---|---|
| QC-1 | S2 | no lockout/rate-limit + no 2FA | OPEN (Phase C probe) | implement or formally accept |
| QB-7 | S2-cand | overview.issues=5 vs health checks=1 | CARRIED | fix or accept |
| QA-A1 | **S2** | mixed unlabeled timezones; scheduledAt stored Dubai-local | **RECLASSIFIED S2 per Phase D brief** (was S3) | fix or accept |
| QA-A2 | S3 | pagination edges accepted | CARRIED | — |

QA-A1 evidence (S2): `POST /workshop/jobs` with `"scheduledAt":"2026-12-15T10:00:00Z"` (UTC)
stored as `2026-12-15 14:00` (Asia/Dubai wall clock, no zone) while `created_at` stays UTC
(`2026-11-30 07:46:36` API ↔ DB identical digits, no zone). Same-row mixed conventions;
scheduled wall clocks differ from the instant sent. Re-verified Phase D (API ↔ DB ↔ UI).

| ID | Sev | Slice | Area | Title | Repro | Evidence | Status |
|---|---|---|---|---|---|---|---|
| QD-1 | S3 | evidence | MIME spoof accepted + stored as declared (no content sniffing); served with declared MIME | init image/jpeg with HTML bytes + matching sha → 201; upload → 200; GET → 200 as image/jpeg | `api/requests/val2_spoof*`, `phase_d_sec.py` output | OPEN |
| QD-2 | S3 | validation | Signature accepts any MIME (text/plain + "abc") and 1-char signer name; no allowlist unlike evidence | sig wrong-mime → 200 | `api/requests/val2_sig_wrongmime.json` | OPEN |
| QD-3 | S4 | UI | Job detail fetches vehicle-photo unconditionally → 404 console error + failed request on jobs without photo (empty state itself renders fine) | IN /jobs/:id → errs:1 fails:1 (404 vehicle-photo) | in-sweep rows; `probe_detail_api.py` output | OPEN |
| QD-4 | S4 | contract | No dedicated GET /sync/conflicts/:id API (app route falls through to static 404); conflicts surface via sync/summary payloads + DB rows | GET guessed conflict path → 404 "No static resource" | `api/requests/conflict_detail.json`, `referenceTaxonomy`-style grep (no endpoint) | OPEN (confirm UI reads conflicts from payloads) |
| QD-5 | S3 | offline | No service worker registered (release build) → no offline shell; reload offline impossible; offline-queue replay unproven end-to-end (API sync contract fully proven: happy/replay/conflict/resolve, no dup) | SW check: no-controller, 0 regs; reload offline → ERR_INTERNET_DISCONNECTED; DB unchanged post-reconnect | `phase_d_sw.py`, `off2_*`/`offc_*` screenshots, `sync_*.json` | OPEN |
| QD-6 | S4 | UI | 768 shows same vehicle-photo 404 noise as 390 (QD-3) | IN768 /jobs/:id errs:1 | in-768 output | OPEN |

## Phase C evidence audit (8080 vs 8090)
- All Phase C **API** evidence predates the 16:26 hijack (file timestamps) → valid TrueReport :8080.
- 8 UI screenshots in the hijack window quarantined to `invalid_hijack/` and re-captured on the clean stack.
- Phase C report + defects record the incident. No API evidence re-test needed; UI re-captures done where flagged.
