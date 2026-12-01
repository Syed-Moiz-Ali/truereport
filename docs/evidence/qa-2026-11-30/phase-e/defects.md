# Defects — Phase E (release readiness, 2026-11-30)

No product code changed. 2FA not tested (product decision). Harness + evidence only.
API host: **http://127.0.0.1:8090**. Workshop admin :8146, platform admin :8147
(relaunched with `--dart-define=API_BASE_URL=http://127.0.0.1:8090`).
PUBLIC_BASE_URL (live API process): default `http://localhost:8080` (no env override;
process command line carries no PUBLIC_BASE_URL; machine/user env unset).

## Release blocker board

| ID | Sev | Area | Status | Owner decision needed |
|---|---|---|---|---|
| QC-1 | S2 | no lockout/rate-limit + no 2FA | OPEN (Phase C probe) | implement or formally accept |
| QB-7 | S2-cand | overview.issues vs health | CARRIED | fix or accept |
| QA-A1 | **S2** | mixed timezones; scheduledAt Dubai-wall-clock | RECLASSIFIED per Phase D brief | fix or accept |
| QA-A2 | S3 | pagination edges | CARRIED | — |
| QD-5 | S3 | no service worker → no offline shell | CARRIED (Phase D) | implement SW or accept |
| QD-1 | S3 | MIME spoof stored as declared image/* but not executable; public path fail-closed | PROVEN stored+served raw on tech endpoint (nosniff, no exec); ImageIO transcode blocks public | consider uniform decode-check |
| QD-2 | S3 | signature accepts any MIME/1-char name/3MB | PROVEN accepted+stored; empty/invalid/method rejected | — |
| QA-E1 | **S2** | PUBLIC_BASE_URL points at :8080, not deploy host | PROVEN: published publicUrl + QR payload use http://localhost:8080 | set PUBLIC_BASE_URL=http://localhost:8090 (dev) / deploy domain (prod) or accept |
| QA-E2 | **S2** | generated PDF contains zero evidence photos (gallery heading with broken imgs) + no signature image/QR | PROVEN: pdf image inventory = 2×560B icons; template binds photo.imageUrl but print path passes token=null → null; dataUri computed never bound | fix template binding (use dataUri) or accept |
| QA-E3 | S3 | UI Reject button click opens no dialog (headless tap) — reject verified via API + verified in UI/API | screenshots jobB_reject_dialog(2) show no dialog; API reject 200 path below | confirm dialog behavior headed or accept API proof |
| QA-E4 | S4 | Workshop avatar-menu Sign out tap does not complete signout headless (3 attempts, menu renders) | `signed_out3__1440.png`; logout API 204 + refresh-reuse 401 proven | headed retest or accept (auth guard proven both directions) |
| QA-E* | — | — | (filled as found) | — |

## QD-1 exploitability (evidence: `security/qd1_*.json`, `qd1_render__1440.png`)

- Init accepts HTML/SVG/PNG/truncated bytes declared as image/jpeg (201) on items
  whose evidence rules do not decode-check at init (SUS-FRT-01); ENG-OIL-01 init
  rejected the same SVG (422 EVIDENCE_INVALID) — per-item rule variance recorded.
- Stored VERIFIED with matching sha; served raw on tech content endpoint 200
  `Content-Type: image/jpeg`, no Content-Disposition, bytes exact, with
  `X-Content-Type-Options: nosniff` present.
- Browser execution test (auth header, direct navigation): document.contentType
  stays `image/jpeg`, title unchanged, zero dialogs → **no script execution**.
- Public-report pipeline is fail-closed: derivatives are re-encoded via ImageIO
  (`ReportGenerationService.generateDerivatives`); non-image bytes throw
  "Evidence image cannot be decoded" → generation fails, no silent XSS.
  Public photo/video endpoints serve derivative bytes inline with stored (real
  image) mime + `nosniff` + CSP frame-ancestors none.
- Verdict: **S3** (spoof storable + served raw on authenticated endpoint, but not
  executable in Chrome and neutralized on the public path). Recommend server-side
  image decode-check at init/complete uniformly.

## QD-2 exploitability (evidence: `security/qd2_signature_matrix.json`)

- Empty/invalid base64 → 422; unknown method → 422; wrong MIME (text/plain) →
  200 (mime ignored, stored image/png); 1-char name → 200; 3MB base64 → 200.
- No cross-user forgery path (caller-scoped `requireJob` + `requireEditable`).
- Verdict: **S3** — authorized-signer input laxity only; empty/forged-blocked
  cases already 422. Recommend min-length + size cap + PNG re-encode check.

## QA-E2 PDF photo evidence (evidence: `pdf/jobA.pdf`, `security`-independent)

- `GET /workshop/jobs/{id}/report/pdf` → 200, 12 pages, 544721 bytes, byte-identical
  to public `/r/{token}/pdf`. Metadata clean (Skia/PDF, no paths/secrets/IDs).
- Image inventory (pypdf): only 2×560B PNG icons — **zero evidence photos**, no
  signature image, no QR/link block. Gallery heading present with (broken) cells.
- Root cause: `print-report.html:1739` binds `${photo.imageUrl}`; the print path
  (`printPage`, token=null) yields null URLs, while `ReportPdfService.addDataUris`
  computes `dataUri` that no template binds (dead code).
- Verdict: **S2** — official customer deliverable missing its core evidence.

## QA-E1 deployment blocker (evidence: `api/requests/publish_A.json`, `qr/jobA.png`)

- `POST /jobs/{id}/publish` → `publicUrl: http://localhost:8080/r/<token>`;
  QR decodes (cv2) to the exact same :8080 URL. Workshop UI/tests must rewrite
  host to :8090 explicitly (done in probes, recorded here — never silent).
- Release rule: wrong-host public link = S2. Any customer opening the shipped QR
  lands on a dead/hijacked port.
