# Batch 4 report — PWA, headed proof, cross-browser, 1024

## QD-5 — PWA shell (D1 Web/PWA target)
- Branded `web/manifest.json` (technician + workshop had template placeholders;
  platform already branded) and `index.html` titles/meta (`TrueReport
  Technician`, `TrueReport Workshop Admin`). Theme colors aligned to the app
  splash (`#f4f1ea`/`#0c6b4f`).
- Release build emits `flutter_service_worker.js` (verified in `build/web`);
  offline queue already ships (sync outbox + `serverConflictsProvider`
  offline fallback); QB-1 splash doubles as the offline shell.
- Manual: release load registers the controller; airplane re-checks queued
  outbox (Phase D offline matrix carried).

## QA-E3 — reject path, headed
Old harness headless tap opened no dialog; current UI is inline (reason note
+ Reject button, no dialog by design). RELEASE GATE (2026-12-01) SUPERSEDES
all earlier headed claims: headed Chromium reject E2E on a disposable
PENDING_REVIEW job — empty reason → inline "A reason is required.", zero
POST /reject fired; with reason → POST /reject 200, job REJECTED,
JOB_REJECTED audit row; zero console errors, zero failed requests. Evidence:
`release-gate/qa_e3_reject.json` (+ `har/qa_e3.har`,
`screenshots/workshop_reject_{detail,form,validation,result}_1440.png`,
`console/qa_e3.log`). Widget test + Phase E API reject retained as
regression coverage only.

## QA-E4 — sign-out, headed
Headed Chromium + Firefox: Settings tab → Sign out (last match, role=button)
→ lands on `/signin`. Logout API 204 + refresh-reuse 401 carried. Evidence:
`batch4/headed.json` `chromium/firefox_qa_e4_signed_out=true` +
`*_workshop_signedout_1024.png`.

**Logout-revocation fix (found by this verification):** the headed run showed
`POST /auth/logout` always 401'd with no `Authorization` header — logout was
listed in `ApiClient.isAnonymousPath`, which strips the bearer token, so the
server never revoked the session and the refresh token stayed live after
"sign out". Removed logout from the anonymous list (it is authenticated, not
`permitAll`); direct logout now 204. Test: `logout_headers_test` 3/3; headed
sign-out re-verified post-fix (logout 204, zero console errors).

## F-1024 — 1024 screenshots
Workshop home/detail + platform dashboard/review + technician jobs at
1024x768 (Chromium + Firefox, 15 shots): `batch4/shots/*_1024.png`. Zero
console errors, zero failed API requests on both engines.

## F-firefox — full core flow
Firefox (Playwright 1572): workshop login → jobs → detail; platform login →
dashboard; technician login → jobs. Evidence: `batch4/headed.json` firefox
block + shots. No console errors; no failed API requests outside the
offline-fallback paths.

## F-webkit — engine installed, app renders, form submit blocked
Playwright WebKit 27.2 installed (`playwright install webkit`). The app
renders on all three builds (first frame, 0 console errors, home/detail/
dashboard/review/jobs shots captured). BUT login cannot complete: typed text
lands in the fields, yet the submit never fires — the semantics overlay
intercepts pointer events on the Sign in button (Playwright hit-test), and
keyboard Tab focus escapes to FLUTTER-VIEW instead of reaching the next
field. Chromium + Firefox submit the identical tree cleanly. Verdict:
**unsupported pending real-Safari verification** (release notes); not a
product-code defect — no app change can fix engine hit-testing. Evidence:
`batch4/headed.json` webkit block (`logged_in: false`), `dbg_webkit*.py`,
webkit shots (render-only).

## F-native — record
No APK/IPA ships (deploy target is Web/PWA per D1; only `platform-tools`
present, no Android SDK platforms). No native smoke possible in this
environment — recorded as a gap, not a defect.

## F-2fa-ui — hidden by default (D5)
- `login_no_2fa_test` (workshop) + `login_no_2fa_test` (platform) + existing
  technician `signin_audit_test` (`sign-in-code` findsNothing in normal
  state): fresh renders expose email+password+submit only. The challenge
  branch renders solely on a server `AuthChallenge`, which the server never
  issues (QA-A3: enroll 403 / TOTP_DISABLED 409). No schema drops.

## Verification summary
- `mvn test`: 50/50 (unchanged since Batch 3; no server change in Batch 4).
- Flutter: workshop +1 (`login_no_2fa_test`), platform +2
  (`login_no_2fa_test`, router-404 + bulk-copy carried); `flutter analyze`
  clean on all 3 apps (re-run at gate).
- Headed: `tools/qa/rem_b4_headed.py` → `batch4/headed.json` + shots.
