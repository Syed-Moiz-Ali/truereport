# Release gate report — 2026-12-01 (test-only, no product code changes)

## Part A — evidence reconciliation
- Old Batch 4 `headed.json` said `"headless": true` and QA-E3 was "skipped".
  Both are SUPERSEDED by `release-gate/headed.json` (`"headless": false)
  and the A1/A2 runs below. `batch4.md` carries the supersede note.
- QA-E3 (was: skipped): headed Chromium (`headless: false`) reject E2E on
  disposable PENDING_REVIEW job JOB-557B0410 — empty reason shows inline
  "A reason is required.", zero POST /reject fired (HAR: the single POST
  /reject is the real submit); with reason → POST /reject 200, job
  REJECTED, 1x JOB_REJECTED audit row; zero console errors, zero failed
  requests across 54 HAR entries. Evidence: `release-gate/qa_e3_reject.json`
  + `har/qa_e3.har` + `screenshots/workshop_reject_{detail,form,validation,result}_1440.png`
  + `console/qa_e3.log`.
- QA-E4 (was: headless + 401 logout noise): headed Chromium + Firefox —
  Settings → Sign out → /signin; POST /auth/logout 204; zero failed
  requests; zero console errors; refresh-token reuse → 401. The earlier 401s
  were the pre-fix anonymous-logout defect (fixed Batch 4); the release
  builds under test include the fix. Evidence:
  `release-gate/qa_e4_signout_{chromium,firefox}.json`.
- QA-E3/QA-E4 ledger evidence columns now point at the gate files; the old
  "skipped"/"headless" notes are superseded, not deleted.

## Part B — deploy gates
- B1 TLS/HSTS: BLOCKED — no TLS endpoint exists in this environment (no
  :443/:8443 listener). Required: terminating proxy with HSTS + the
  app-level headers already verified (`nosniff`, `DENY`, CSP on public
  reports). CONDITIONAL GO condition.
- B2 WebKit: engine installed; app renders with 0 console errors on all 3
  builds, but form submit does not dispatch through the WebKit semantics
  hit-testing (typed text lands, submit never fires; keyboard focus escapes
  to FLUTTER-VIEW). Owner acceptance required: **Chromium + Firefox only;
  Safari unsupported pending real-Safari verification**. No Safari in the
  verified matrix → CONDITIONAL GO at best; NO-GO if Safari is required.
- B3 V142 dry run: PASS — live schema at V142/success, 78 jobs / 5 non-null
  rows all 10:00 UTC; scratch copy rewound to 14:00 → V142 forward touched
  exactly the 5 non-null rows (75 untouched) → documented rollback restored
  14:00. Scratch dropped; production only SELECTed. (`migration/`)
- B4 real SMTP: BLOCKED as a deploy condition — no staging provider exists;
  fake provider + allowlist verified E2E (`batch5/delivery.json`). Do not
  enable real sends without a staged provider + allowlist review.
- B5 backup/restore sanity: PASS — full table dump restored to scratch with
  identical row counts (78 jobs, 5 non-null scheduled_at); 48k storage files
  intact across API restarts. (`backup_restore.json`)
- B6 end-to-end smoke (release builds, Chromium): API flow DONE on fresh
  job JOB-3F67A18A — 30/30 assessed, PUBLISHED + ACTIVE link, 630KB admin
  PDF == public PDF (normalized; only render-run node counters differ),
  QR PNG 14KB, public report 200 with images, non-allowlisted delivery
  gated 403 (allowlisted E2E in Batch 5), revoke 200 → page + PDF dead
  (404/410). Headed screenshots: 6/6 PASS (workshop/platform/tech at
  1440 + 390, headless:false, 0 console errors, 0 failed requests) +
  public report (sibling ACTIVE link JOB-C45B8CD7, read-only GET; B6 job's
  own link was revoked by the flow, and rotate on a revoked link correctly
  409s LINK_NOT_ACTIVE) renders fully headed: grade, 30/30, masked PII;
  1 console 401 = missing /favicon.ico (verified by direct GET), cosmetic
  follow-up, not a report-flow defect. (`smoke/headed.json`,
  `smoke/public_headed.json`, `smoke/*_{1440,390}.png`,
  `smoke/public_report_1440.png`, `smoke/b6_{1440,390}.har`.)

## Part C — decision
- Ledger: 43 issues, 0 OPEN (38 VERIFIED, 4 CLOSED-BY-DECISION, 1 PROPOSED-CLOSE
  awaiting owner: QB-4). `ledger_delta.md` lists the gate-period row changes.
- Release notes: WebKit unsupported, no native ship, HSTS at proxy, 2FA
  disabled, VIN/workshop rules, QB-4 guards deliberate, logout revocation fix.
- Verdict: CONDITIONAL GO — all executable gates pass (A1, A2, B3, B5, B6);
  ship when (1) TLS-terminating proxy with HSTS in front, (2) staged SMTP
  provider + allowlist review before enabling real sends, (3) owner accepts
  Chromium + Firefox matrix (Safari unverified) + QB-4 PROPOSED-CLOSE.
  NO-GO only if Safari-day-one is required. No product defect found; no code
  changed (test-only gate).
