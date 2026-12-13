# GAPS — merged register (AUDIT.1 §9 + AUDIT.2), OPEN/FIXED

Source: AUDIT.1 IMPROVEMENTS.md §9 (GAP-A1…A18, GAP-U1…U13) merged with AUDIT.2 findings. Status at end of AUDIT.2: **no gap closed** (tester-only run; fixes are product work). Refinements noted where AUDIT.2 changed the picture.

## API gaps

| ID | Gap | Status | AUDIT.2 note |
|---|---|---|---|
| GAP-A1 | /r/* undocumented | **FIXED (FIX.2 `0873c487`)** | 12 public paths documented in /v3/api-docs (Public reports tag); V-OPENAPI-03 |
| GAP-A2 | No error docs/per-op security | **FIXED (FIX.2 `0873c487`)** | All 255 API ops document 400/401/403/404/409/422/500 + ProblemDetail; /r ops carry explicit empty security |
| GAP-A3 | No per-item generate; backfill defaults maximal | OPEN (refined) | Dry-run counts now 27 enqueued for ITEM scope; empty-body {} still maximal (not re-executed) |
| GAP-A4 | Create-time translations dropped | **FIXED (FIX.3 `4834862e`)** | saveOverlays persists PENDING_REVIEW rows (map + legacy *Ar merged); desk queue verified V-TRANS-01…03 |
| GAP-A5 | No second platform admin | **FIXED (FIX.2 `2c949c2c`)** | POST/GET/PATCH /platform/admins + seeded platform.b; maker-checker end-to-end V-TPL-05…07 |
| GAP-A6 | Deactivate empty reason; disabled sign-in | OPEN | B-WS-04 {} deactivate 200 reproduced |
| GAP-A7 | No job delete/bulk actions | OPEN | Jobs accumulate; cancel is the only terminal tool |
| GAP-A8 | No mark-all notifications endpoint | OPEN (UI works around) | Tech UI mark-all executes (loops); workshop has none |
| GAP-A9 | Unknown-id inconsistency | OPEN | Q2: 200-empty vs 422 vs 404 by family |
| GAP-A10 | Unpaginated items; paged bounds | OPEN | Notifications/paged still accepts page=-1 (Q2) |
| GAP-A11 | Idempotency uneven (12/~139 mutating) | OPEN (improving) | Delivery enforces key (400 without); job/tech creates verified |
| GAP-A12 | Health misses dangling refs | OPEN | Q3 health page: only translations error |
| GAP-A13 | Audit search by reference incomplete | OPEN | E18 sweep stands |
| GAP-A14 | minVideos hardcode | **FIXED (FIX.3 `c70dbc26`)** | Published rules enforced exactly (zeroes honored); EvidenceRuleMinimumsTest + V-MINVID-01…03 |
| GAP-A15 | Sync lost-update window | OPEN (refined A2-NEW-01) | Conflict machinery works post-first-update; create-vs-create still loses |
| GAP-A16 | guide-images 500 envelope | **FIXED (FIX.3 `b48e24cd`)** | BAD_MULTIPART 400 / UPLOAD_TOO_LARGE 413 in standard envelope; V-MULTI-01…04 |
| GAP-A17 | Doc auto-code (API) | OPEN (refined A2-NEW-02) | UI generates code client-side; API-direct still 422 |
| GAP-A18 | Category undeletable | OPEN | B-CLEAN-CAT2 still 409 after item retire |

## UI gaps

| ID | Gap | Status | AUDIT.2 note |
|---|---|---|---|
| GAP-U1 | Duplicate “In review” chips | OPEN | Q3 items 390 re-confirmed |
| GAP-U2 | Dashboard Flow contradiction | OPEN | Q3 dashboard re-confirmed (0 +37) |
| GAP-U3 | API-down skeleton forever | **FIXED (FIX.2 `4c991155`)** | Sweep of 27 `.when` sites: 2 non-retry branches fixed + 6 message normalizations; retry widget tests (catalog, failed-jobs, Workshops) |
| GAP-U4 | 390px clipping | OPEN | Dashboard range, items tabs, workshop chips (Q3) |
| GAP-U5 | Derived vs authored spec | OPEN | Unchanged (A-FF-13) |
| GAP-U6 | Completed-item tap no-op | OPEN | Not retested; summary path verified |
| GAP-U7 | FR partial strings; sign-in toggle | OPEN (extended) | + DE essentially untranslated (A2-NEW-03) |
| GAP-U8 | No live evidence/band guidance | OPEN | Server validation strong; in-sheet guidance absent |
| GAP-U9 | Offline drain/conflicts | **FIXED (FIX.3 `ac89da76`)** | 415 root cause fixed (octet-stream), ordered+resumable drain, conflict recording; drain tests + V-DRAIN-01 |
| GAP-U10 | Pre-submission counts 0 | OPEN | B-TEC-06B reproduced (itemsAssessed=0, notes present) |
| GAP-U11 | Bundle ×5 fetch | OPEN | Traced again? (AUDIT.1 trace stands; not re-traced in AUDIT.2) |
| GAP-U12 | Notifications parity/settings scope | OPEN (partial) | Tech mark-all UI verified working; workshop still per-id |
| GAP-U13 | Keyboard/a11y depth | OPEN (partial) | Focus ring verified; SR pass not run |

## New AUDIT.2 gaps

| ID | Gap | Status |
|---|---|---|
| GAP-A19 | First-save version window (create-vs-create lost update, PUT + sync) | OPEN → A2-NEW-01 |
| GAP-A20 | Scratch-DB replay impossible for app user (no CREATE SCHEMA); no CI flyway-migrate job | OPEN → MIGRATION.md (CI boot-twice is mitigations) |
| GAP-U14 | Languages readiness Content 0/2124 vs desk REVIEWED counts (two denominators) | OPEN → A2-NEW-06 |
| GAP-U15 | Delivery allowlist invisible to operators (403 with no discovery path) | OPEN → A2-NEW-04 |
