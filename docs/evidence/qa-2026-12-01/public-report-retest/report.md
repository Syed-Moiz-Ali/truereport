# PUBLIC REPORT RETEST — independent validation (2026-12-01)

**Verdict: CONDITIONAL GO** (public report + report flow verified end to end;
TLS/HSTS, real-SMTP staging, and native-app smoke remain explicit deploy
conditions, same as the release gate).

## What "independent" means here
- Fresh platform admin `platform.retest@truereport.test` created for this
  retest (SQL clone of the kept admin hash; `sql/new_platform_admin.sql`).
- Fixtures built through the real product APIs only (no synthetic triggers):
  Workshop B → workshop admin → technician → 30-item job with a real DEFECT,
  a real ATTENTION, a real 2-photo item, 30 real videos → approve (with
  safety-cap reason) → publish with PDF enabled → ACTIVE link.
  Harness: `tools/qa/retest_flow.py`; result: `fixtures.json`.
- The implementer's earlier evidence was used as a starting point only;
  every number below was re-observed.

## S2 defect — found, fixed, re-verified (was: NO-GO, now closed)
- **Defect**: seeded evidence rules demanded 15-char free-text notes while
  `allow_free_text_note = FALSE`, making ATTENTION/DEFECT unsubmittable
  (422 both ways). Minimal repro saved at
  `api/requests/defect_repro.json`.
- **Fix** (this codebase, minimal): `DefaultChecklistSeeder` now emits
  `min_notes_chars = 0` for all three rules (+OBD variant); V143 migrates
  existing rows (`UPDATE ... SET min_notes_chars = 0 WHERE ... AND
  allow_free_text_note = 0`); the NOTES_NOT_ALLOWED guard and structured
  issue fields are untouched.
- **Guards**: seeder rule unit test, DB invariant test (0 violating rows),
  full-stack MockMvc test (ATTENTION 200, DEFECT 200, notes → 422,
  checklist advertises no note requirement), technician widget test (no
  notes box, structured selector, submit succeeds).
- **Migration effect on this DB**: schema V142 → V143; all 90 seeded rule
  rows now `min_notes_chars = 0`; no custom rows touched (none exist).

## §1 Fixtures (real)
- JOB-9CF65E13 (01a2313f-0aa4-7e4a-b307-af0ede245a81), 30/30 assessed,
  DEFECT BRK-PAD-01 (2 photos + video + full issue values + measurements),
  ATTENTION tyre item with FL measurement, every other item NO_ISSUE with
  photo + video. APPROVED → PUBLISHED, link ACTIVE, PDF enabled.
- JOB-570B7168: zero-evidence probe — `complete` → **422
  COMPLETION_BLOCKED** (evidence rules). A zero-evidence publish is
  impossible through the product, so live empty states cannot be produced;
  empty states are covered by `PublicReportCompletionTest` (honest
  empty-state rendering with no media) instead.

## §2 Content (headed Chromium, `retest_check.py`, 0 console errors)
- Overview: real vehicle/customer (`Retest O***` masked)/workshop
  (Workshop B)/technician, grade **A** with band check `{total 30, passed 28,
  rate 93 → A}` recomputed live from rendered rows — snapshot-derived, not
  hardcoded (a single defect still yields A; the non-A mapping is pinned by
  the server render test with grade C).
- Categories 6, items 30 — match DB.
- Key findings 2 (defect + attention), each with its **real owning
  category** ("Braking Systems & Tyres"), note, measurement and evidence.
  No hardcoded "Braking System" label path remains.
- **Real 2-photo item**: card exposes 2 URLs → dialog shows 2 thumbs → thumb
  click swaps the main image → lightbox opens the correct image
  (`dialog_thumbs 2`, `lightbox_matches_thumb true`,
  `screenshots/retest_dialog_2photos.png`).
- Damage map: 25 parts, 2 real zones (BRK-PAD-01 defect, tyre attention),
  4 wheel regions linked (tyre item covers FL/FR/RL/RR), map click selects
  the zone panel. No fake pins or bogus mapping.
- Tyres: 4 assemblies with real measurements; no fabricated
  pressure/brake-pad cells (mapper keeps those keys empty solely because
  Thymeleaf SpringEL throws on missing keys — print-template compat).
- Gallery: **31 cards == 31 PUBLIC_FULL photo assets**, all load, all
  token-scoped `/photo/`, filter count 31. Videos: **30 == 30 video
  assets**, token-scoped, playback `readyState 4, err 0`.
- Verification: 64-char hash, report number, finalized/published dates,
  version. PII masked (no emails, no full names/VINs in HTML).
- No `#documents`, none of the banned hardcoded strings; favicon fix holds
  (zero `/favicon.ico` 401s, zero console errors, zero failed requests).

## §3 PDF + tokens
- PDF-enabled link: Download button renders; `/pdf` → 200, 660,505-byte
  valid PDF. Admin PDF == public PDF (byte-identical after render-run
  metadata normalization; `admin.pdf` vs `public.pdf`).
- `pdfDownloadEnabled=false` path: covered by the release-gate link (no
  buttons, `/pdf` 404); this retest's link was created with the flag on.
- Rotate: new token works, old token 404s (page too).
- Revoke: 200 → page, PDF, photo, video AND vehicle-photo all dead (404).
- Random token → neutral 404. Tampered token on photo/video/vehicle-photo/
  pdf → 404 ×4. Unknown derivative id on valid token → 404.

## §4 Language
- EN complete; ES bundle carries the report keys incl. new `noVideos`
  (file-level check). FR has 3 keys → English fallback (known boundary,
  recorded, not a defect). `?lang=` ignored by design (English-only
  product); page still renders 200.

## §5 Regression (mapper/messages changed)
- Workshop approve → publish → report PDF re-exercised on the retest job
  (with safety-cap reason): 200s throughout; admin PDF valid.
- Platform document types: 5 rows (known generic content, unchanged);
  JOB_PUBLISHED audit row present.
- Technician inspection flow: exercised by the fixture run itself.
- Document pipeline: unchanged code path (out of scope to alter).
- Main PDF still embeds evidence photos (660KB PDF; photo derivatives
  served 200 during the headed pass).

## §6 Responsive / a11y / perf
- 1440 + 390 screenshots, no overflow either way; keyboard opens/closes the
  dialog, Escape + arrows work in the lightbox; all gallery images have
  alt text; LCP probe: page interactive in ~414ms locally; no layout shift
  observed (image boxes are aspect-locked).

## §7 Release gates still open (rechecked, unchanged)
1. TLS/HSTS: BLOCKED — no :443/:8443 listener on this box.
2. Safari/WebKit: unsupported; owner acceptance required (Chromium+Firefox).
3. Delivery: staging send needs a real provider + allowlist review (fake
   provider only). No emails/SMS sent in this retest.
4. Migration: schema is now V143 (V142 dry-run evidence superseded);
   re-verify the dry-run discipline on a production-like dump before deploy.
5. Backup/restore: row counts recorded in `counts.json` (jobs 2, photos 31,
   videos 30, links 1→revoked→reactivated for the PDF check, versions 1).

## Verdict: CONDITIONAL GO
Ship the public report + report flow when (1) TLS-terminating proxy with
HSTS is in front, (2) staged SMTP provider + allowlist review before real
sends, (3) owner accepts the Chromium+Firefox matrix. NO-GO only if
Safari-day-one is required.

## Files
- `report.md` (this), `fixtures.json`, `counts.json`,
  `counts_token.json`
- `screenshots/retest_*` (overview 1440/390, dialog-2-photos, damage map,
  gallery, videos, verification, public_390_full)
- `har/retest_1440.har`, `console/retest.{log,json}`
- `api/requests/flow.json`, `api/requests/tokens.json`,
  `api/requests/defect_repro.json` (original S2 repro, pre-fix)
- `sql/new_platform_admin.sql`
- `test-output.txt` (full suite: **57/57, BUILD SUCCESS**)
- `admin.pdf`, `public.pdf` (byte-identical modulo render metadata)
