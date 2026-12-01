# Gate ledger delta — 2026-12-01 release gate (test-only, no product changes)

Supersedes Batch 4's headless evidence where noted. No issue changed state
except QA-E3 (see below); all other rows only gain precise gate evidence.

## Changed rows

### QA-E3 (S4, E) — VERIFIED (was: VERIFIED on skipped headed + widget/API proof)
- OLD evidence: "`approve_reject_test` (tap→inline validation, no API call);
  headed skipped w/o PENDING_REVIEW fixture; API reject 200 carried" +
  trailing note "dialog never opened headless".
- NEW evidence (this gate, all headed Chromium, 1440x900): disposable
  PENDING_REVIEW job JOB-557B0410 — empty reason → inline "A reason is
  required." with zero POST /reject fired (HAR-verified: the single POST
  /reject in 54 entries is the real submit); with reason → exactly one
  POST /workshop/jobs/{id}/reject → 200; job REJECTED; 1x JOB_REJECTED
  audit row; zero console errors, zero failed requests.
  Files: `release-gate/qa_e3_reject.json`, `release-gate/har/qa_e3.har`,
  `release-gate/screenshots/workshop_reject_{detail,form,validation,result}_1440.png`,
  `release-gate/console/qa_e3.log`.
- Reason for change: the gate requires real headed proof, not a widget-test
  stand-in. The old widget/API evidence stays valid as regression coverage.
- Incident note (harness, not product): during headed development an
  earlier disposable gate job (JOB-914AFC84) was approved by a mis-targeted
  Playwright tap (adjacent Approve button; approval needs no reason so it
  went through silently with no failed assertion at that step). The final
  A1 run guards every tap: button identity verified via accessible name,
  job asserted PENDING_REVIEW before submit and REJECTED after, and
  expect_response pins the exact POST /reject URL — a mis-tap can only
  fail loudly, never pass silently. The approved scratch job is disposable
  test data (customer "Gate Reject").

### QA-E4 (S4, E) — VERIFIED (evidence sharpened, verdict unchanged)
- OLD evidence: headed Chromium+Firefox sign-out + 204 post-fix.
- NEW evidence: headed Chromium AND Firefox, `headless: false` recorded in
  JSON (`release-gate/qa_e4_signout_{chromium,firefox}.json`):
  /signin landing, POST /auth/logout 204, refresh-token reuse 401,
  zero console errors, zero failed requests. The pre-fix run's 401 logout
  entries in `batch4/headed.json` are superseded (wrong build).

## Batch 4 note added (no code change)
- `batch4.md` carries: "Superseded by release-gate/headed.json — the earlier
  run was headless and skipped QA-E3." The 15 screenshots, Firefox/WebKit
  findings, and PWA work stand as recorded; only the QA-E3/QA-E4 claims move
  to the gate files.

## WebKit (F-webkit) — unchanged: declared unsupported
- Engine installed; app renders with 0 console errors on all 3 builds; form
  submit does not dispatch through the WebKit semantics hit-testing
  (typed text lands, submit never fires; keyboard focus escapes to
  FLUTTER-VIEW). Pending real-Safari verification — release notes carry it.
