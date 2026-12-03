# Test results

## Backend baseline
`mvn -q test` — FAIL: 62 tests, 0 failures, 1 error, 0 skipped. TechnicianAssessmentNotesTest.structuredFindingsSubmitWithoutNotes fails at evidence initialization with DUPLICATE_EVIDENCE. MySQL schema 146 validated; no baseline migration necessary.

## Flutter baseline
`flutter analyze` — running.

## Security and integration verification
Pending implementation. No completed phase or production-readiness claim.

## Phase 01 security regression run
`mvn -q -Dtest=JobSecurityIntegrationTest,TechnicianAssessmentNotesTest test` � PASS: 8 tests. New security cases execute production services and SQL against MySQL. Existing assessment test drives real HTTP, uploads photos/videos and verifies structured findings. V147 applied successfully and subsequent startup validates schema 147. Not evidence for full lifecycle/mobile/UI/concurrency/migration repair-fixture coverage.

## Current verified checkpoints
- Full backend suite: 87 tests, 0 failures/errors/skips after signature idempotency, real report signature, outbox removal and history/staff changes. Page query batching was added afterward and has a focused run in progress. XML reports are authoritative.
- Full Flutter workspace analyzer: PASS, no issues (66.2s), including staff/history/retry changes.
- Workshop Admin: 21 tests PASS. Platform Admin: 7 PASS at previous checkpoint. Technician: 252 PASS with 3 pre-existing shift golden failures reproduced using baseline source; generated failure images restored, expected goldens unchanged.
- Job security integration checkpoint: 20 tests covering signatures, submission-history integrity/tenant access, staff disable lifecycle and prior publication/evidence cases. Real MySQL; real Chromium PDF output. Latest query batching extension awaits result.
- Actual browser: signed in and created own draft JOB-902A2F30, validated required fields and template selection, verified draft report actions hidden and edit persistence. Vehicle make accidentally edited during coordinate-based odometer check; no claim of successful odometer edit.
- PDF: real English/Arabic output, rendered every page; reviewed contact sheets plus final signature/verification pages. Footer overlap fixed; missing identity fields display unavailable marker. Signature spills to a dedicated final page for fixture report, with no clipping. Mixed-language master content remains a translation-readiness concern.
- Open verification: clean database/migration repair fixtures, complete 3-role browser/mobile workflow, offline interruption/conflict recovery, delivery provider failure scenarios, real Arabic translation readiness, broad accessibility/responsive checks, final independent audit.

## Current verification checkpoint
- Workspace Flutter analyzer PASS, no issues (`flutter-analyze-final.log`). Workshop Admin 22/22 and Platform Admin 7/7 tests PASS. Technician 253 pass, three pre-existing shift golden differences reproduced on original source; generated failure images restored, expected goldens unchanged.
- Workshop inline video playback verified with a real verified six-second MP4: decoded 320x240, played to completion, replay/pause worked, close disposed the video element; 390x844 layout inspected. Review evidence DTO includes MIME. Technician Android debug APK build PASS; physical device remains disconnected and no emulator is installed.
- A fresh backend full rerun found intermittent simultaneous-booking deadlock. Root cause was an unlocked membership read in requireActiveTechnician despite the intended lock order. Replaced it with lockForScheduling before job locks/conflict current reads. Repeated concurrency regression PASS: 10 booking races plus duplicate-idempotency test. Full suite rerun underway; earlier 97-test pass is not substituted for the new result.
- Query regression measured eight SQL statements for both one and twenty published jobs. Real SMTP test covers connection refusal, backoff, dead-letter, manual retry budget, actual successful PDF attachment and no duplicate send. Translation cache transaction test covers rollback and committed invalidation.
- Browser language cycle exposes en/es/fr/de and returns to English. Arabic report rendering is verified separately; Arabic live app selection remains unverified. Do not claim Arabic application runtime verification.
- Permanent retention remains disabled with zero default periods, per user instruction to keep records until administrator configuration. Clean aggregate purge configuration/implementation and final end-to-end/read-only audit remain outstanding.

## Booking lock and Arabic follow-up
- Full backend rerun after booking membership lock fix PASS: 106 tests, zero failures/errors/skips, including ten booking races, SMTP receiver and both isolated migration scenarios. Added Arabic registry regression then passed separately, making current XML total 107 passing cases.
- Arabic UI catalogs were shipped but omitted from languages.json. Registered Arabic with RTL direction; regression confirms all three applications advertise their existing Arabic catalogs. Actual Workshop Admin Settings selection and jobs page RTL rendering verified in browser; QA language restored to English.
- Browser revealed status labels used remoteEnglish explicitly. Job/reference status call sites now pass the active UiStrings bundle. Added selected-language regression; Workshop Admin analyzer PASS and 23 tests PASS. Corrected Arabic job status wording. Release web rebuild underway for final live-label check.

- Final Workshop Admin release web build PASS. Live Arabic queue verification now confirms all ten lifecycle filter labels/counts and card badges resolve through Arabic; QA session restored to English.
