# Phase E report — Review / report / public link / delivery (2026-11-30)

App builds: workshop admin :8146, platform admin :8147 (both relaunched
`--dart-define=API_BASE_URL=http://127.0.0.1:8090`); API :8090 dev, seed disabled.
No product change. 2FA not tested (product decision).

## Verdict
Release: **NO-GO** — two new S2 (QA-E1 wrong-host public link/QR; QA-E2 PDF missing
all evidence photos) plus carried S2 (QC-1, QA-A1) and S2-candidate QB-7.

## 1. Surface coverage

| Surface | Signed-out | Signed-in | Verdict |
|---|---|---|---|
| workshop /signin | premium split-screen renders | n/a (login OK) | PASS |
| workshop /workshop dashboard | → /signin | 65 jobs, KPIs, reports panel; counts match API | PASS |
| workshop jobs queue + filters + search | → /signin | pills + table render; search box tap did not filter (S4 note) | PASS* |
| workshop job detail (assigned/spoof) | → /signin | lifecycle pills, customer/vehicle, assignment, review panels | PASS |
| workshop job detail (pending/jobB) | → /signin | Pending pill, Approve/Reject buttons, 30/30, 100/A, per-item results | PASS |
| workshop job detail (published/jobA) | → /signin | Published pill, Unpublish/Rotate/Revoke, Approved+Revoked, 30/30 100/A | PASS |
| workshop search | → /signin | semantics+Enter filters to 1 row; raw headless taps miss transparent inputs | PASS* (S4 tooling note) |
| workshop Reject dialog | n/a | headless tap opens no dialog; reject done via API + verified in UI/API | REVIEW (QA-E3 S3) |
| platform /signin | portal split-screen renders | n/a (login OK after coord fix) | PASS |
| platform /dashboard | → /signin | 3 workshops, 11 techs, 62 active, 1 published; approval banner | PASS (banner count vs API — see QB-7 note) |
| platform /audit-log | → /signin | 517 events, filters, export, cards w/ actor+time | PASS |
| platform /checklist/health | → /signin | renders (QB-7 recheck: healthy:false issues:5) | PASS (carried) |
| platform /reports/document-types | → /signin | doc types list renders | PASS |
| public /r/{token} 1440+390 | 200, grade A 100%, 30/30, masked PII, tabs, Download PDF | n/a | PASS (host rewritten :8080→:8090, recorded) |
| public /r/unavailable | 200 neutral page | n/a | PASS |
| public random token | 404 neutral 563B, no enumeration | n/a | PASS |
| public photo/video/pdf | 200 w/ no-store, correct mimes | n/a | PASS |
| public vehicle-photo | 404 correct (no photo on job) | n/a | PASS |
| public IDOR (random uuid / bad token) | 404 both | n/a | PASS |
| technician signature UI | → /signin | name via semantics + draw + clear + redraw + Save; captured chip + DB row (QA UIDCap DRAWN) | PASS |
| technician vehicle-photo UI | → /signin | file chooser opens headless; JPEG uploaded; bytes verified | PASS |

Console: 0 errors on workshop/platform sweeps; 1×404 vehicle-photo noise on tech hub (QD-3 carried).

## 2. API table (report_checks.csv)

| Group | Calls | Result |
|---|---|---|
| review jobA | GET review | 200: 30/30, scorePreview 100, grade A, cap none, 30 findings |
| approve jobA + idempotent replay | 2× POST approve (same key) | 200 APPROVED both; no dup |
| publish jobA + idempotent replay | 2× POST publish (same key) | 200 ACTIVE both; publicUrl host :8080 (QA-E1); snapshot stable across GETs |
| public-link GET | GET | 200 ACTIVE (pre-revoke); REVOKED after revoke |
| QR | GET (Accept image/png; Accept json → 406 noted) | 200 image/png 13765B no-store; decodes exactly to publicUrl |
| report + pdf + pdf-download toggle | GET report/pdf/documents; PUT toggle off/on | READY v1 pdfReady; PDF 200 544721B; 5 docs READY; toggle 200/200 |
| rotate / revoke | POST rotate, GET old/new, POST revoke, GET both | old 404/new 200 after rotate; both 404 after; link REVOKED; qrUrl retained |
| reject jobB (version conflict → retry w/ live v33) | POST reject | 409 then 200 REJECTED; tech sees REJECTED |
| delivery send + replay | POST (EMAIL) | 403 RECIPIENT_NOT_ALLOWED (no allowlisted test recipient configured) — BLOCKED env, policy correct |
| delivery list / platform deliveries | GET ×2 | 200 [] both (nothing sent) |
| webhook badsig / badjson | POST | 401 / 400 correctly |
| webhook valid / replay | POST | 404 (no attempt exists — blocked by delivery env gap) |
| authz matrix | anon/tech/platform/workshopB × routes | 401/403/403/neutral-404 |
| counts/dashboard/overview | GET | consistent (65 total, assigned 59, rejected 1, published 1) |
| public page/assets/IDOR/enumeration | 12 GETs signed-out | all per table; 100/100 random tokens neutral 404 |
| notifications | GET /workshop/notifications | 200; JOB_REJECTED + history present |

## 3. New defects: QA-E1 (S2 wrong-host link/QR), QA-E2 (S2 PDF zero evidence photos),
## QA-E3 (S3 UI reject dialog headless), QA-E4 (S4 signout menu tap headless).
## QD-1 → S3 (no execution; fail-closed public), QD-2 → S3 (signer-side laxity only).
## Delivery E2E BLOCKED (env: no allowlisted test recipient; 403 policy correct).

## 4. QD-1 final: S3 — HTML/SVG stored VERIFIED as image/jpeg and served raw 200 on the
authenticated tech endpoint, but `nosniff` + image/jpeg blocks execution (browser test:
no title change, no dialogs); public pipeline re-encodes via ImageIO (non-image bytes
fail generation, fail-closed). QD-2 final: S3 — empty/invalid/method rejected (422);
1-char name, ignored MIME, 3MB accepted (stored image/png, caller-scoped, no forgery).

## 5. Release blocker board: see defects.md (QC-1 S2, QB-7 S2-cand, QA-A1 S2, QA-A2 S3,
QD-1/QD-2/QD-5 S3, QA-E1 S2, QA-E2 S2, QA-E3 S3).

## 6. Data integrity: review 30/30 100/A ↔ report v1 snapshotHash ↔ DB version row;
5/5 docs READY; link ACTIVE→REVOKED; evidence 30+30 VERIFIED; audit
CREATED/SIGNED×1/PROJECTED×30/COMPLETED/APPROVED/PUBLISHED (+REJECTED/ROTATED/REVOKED);
admin PDF ≡ public PDF bytes; public page shows 100/A/signature/masked PII; counts
65=59+1+1+1+1+2 consistent. ScheduledAt Dubai-wall-clock (QA-A1) unchanged.

## 7. Deployment lens
- PUBLIC_BASE_URL=http://localhost:8080 on the live API → all links/QR/PDF refs point
  at :8080 (S2 QA-E1). Dev needs :8090; prod needs deploy domain.
- HTTPS: n/a (local HTTP). Headers: public no-store + nosniff + CSP/X-Frame DENY +
  noindex; PDF attachment no-store.
- PDF: 12 pages, 544721B, Chrome-rendered, metadata clean — but 0 evidence photos
  (S2 QA-E2), no signature image/QR block.
- Storage: local; evidence survives (no restart this phase). Public content served via API.
- SMTP: fake provider; send blocked by recipient policy (403) — no test recipient
  allowlist configured → delivery E2E BLOCKED (env, not product).
- LibreTranslate: not exercised (report en-only).
- Public 390: renders (screenshots); tap targets visual PASS.
- Perf: review 29/40ms, report 26/31ms, pdf ~1.7/1.9s, public page 29ms p50.

## 8. Evidence: phase-e/ — surfaces.csv, api/report_checks.csv, api/requests/ (~60),
screenshots/{workshop,platform,public-report,technician}/ (~50), pdf/jobA.pdf +
jobA_public.pdf, qr/jobA.png, delivery/, security/, console (inline), sql/, perf/,
defects.md, report.md. Build: workshop :8146 + platform :8147 debug → API :8090 dev.
PUBLIC_BASE_URL=http://localhost:8080 (default). Token redacted.

## 9. 2FA not tested by product decision (requiresTwoFactor=false on all logins).

## 10. Verdict: NO-GO (QA-E1 + QA-E2 new S2; QC-1 + QA-A1 carried S2; QB-7 S2-cand).
