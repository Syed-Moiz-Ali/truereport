# Batch 1 report — S2 release blockers (2026-11-30)

Status: DONE. All five fixes implemented, tested, and manually accepted.

## Scope
QA-E1, QA-E2, QC-1, QA-A1, QB-7 (+ QB-4 decision).

## QC-1 — login lockout
Root cause: `AuthService.login` incremented `failedLoginCount` and saved, then
threw unchecked `ApiException` → the surrounding `@Transactional` rolled back
the increment every time (counter stayed 0; re-probed live). Same flaw in the
TOTP path. Fix: new `LoginFailureRecorder` with `REQUIRES_NEW` methods called
before the throw; `verifyTwoFactor` uses it too. Lockout semantics unchanged
(5 fails → 15 min; generic 401; clear on success).
Tests: `UserLockoutTest` 4/4 (domain), `LoginLockoutIT` 1/1 (real tx: 4× persist,
5th locks, valid-during-lock 401, clear → 200; fixture cleaned up).
Manual: disposable tech, 5 bad logins → locked (`rem_b1_accept.py`).

## QA-E1 — PUBLIC_BASE_URL
`application.yml` default removed; new `PublicBaseUrlGuard` fails fast at
startup when blank. All three `@Value` sites use `${...:}` with no silent
default. `deploy/docker-compose.yml` now requires the var
(`:?` with message); `.env.example` already documented the HTTPS origin;
`deploy/README.md` states the container refuses to start without it;
personal-server example already used the HTTPS origin.
Tests: `PublicBaseUrlGuardTest` 2/2.
Manual: API restarted with `PUBLIC_BASE_URL=http://localhost:8090`; re-publish
→ link/QR host `:8090`; revoked/rotated old tokens still dead.

## QA-E2 — PDF evidence photos
`ReportPdfService` now embeds data URIs for the gallery showcase as well
(`photo-<uuid>` ids resolved; unknown derivatives keep the `imageUrl`
fallback) and `print-report.html:1739` prefers `dataUri`.
Tests: `ReportPdfPhotoDataUriTest` 3/3 (UUID + prefixed ids, item lists, null-safety).
Manual: report retry → PDF image inventory shows every evidence photo;
admin PDF bytes == public PDF bytes.

## QA-A1 — timezone contract
New `InstantTimes` (parse stored/parse lenient/format Z/Dubai day bounds).
Wired into: admin create/update/filters (`parseDateTime`/`parseDate`),
legacy create, `str()` output in workshop + technician services, report
`finalizedAt` (write + lenient re-parse), report `formatDate`, audit times,
overview `recentActivity`, workshop dashboard `generatedAt`.
`V142__scheduled_at_utc_backfill.sql` shifts the 3 audited rows (all Dubai-wall
`2026-12-15 14:00` → UTC `10:00`); rollback + verification documented.
Flutter: wizard sends UTC `Z`; `WorkshopClock.formatInstantWithZone` (+GST)
used for scheduled/appointment displays; technician slot labels carry `GST`.
Contract: `docs/api/contracts.md` (timezone section + quirk index).
Tests: `InstantTimesTest` 7/7; workshop `workshop_clock_test` 5/5; technician
queue tests updated (GST expectations) + full files pass.
Manual: disposable job with `Z` and naive schedules → identical UTC instant
round-trips API → DB → UI.

## QB-7 — relabel
EN/ES/FR `platform_admin` bundles: card `dashChecklistHealth` →
"Namespaces missing EN/AR content", caption + alert title/body rewritten;
server fallback strings updated; config-health checks untouched.
Manual: dashboard card + alert copy; health page unchanged.

## QB-4 — decision (no code)
Maker-checker (`MAKER_CHECKER_SELF_APPROVAL`), platform-may-only-create-
workshop-admins (`ROLE_NOT_PERMITTED`), and `*_BACKEND_DEFINED` taxonomy
guards are deliberate with clear messages. Proposed CLOSED-BY-DECISION,
pending owner confirm at this gate.

## Verification summary
- `mvn test`: **17/17 pass, BUILD SUCCESS** (`UserLockoutTest` 4, `LoginLockoutTest` 1,
  `PublicBaseUrlGuardTest` 2, `ReportPdfPhotoDataUriTest` 3, `InstantTimesTest` 7).
- Technician `flutter test`: **225/225 pass** (4 shift goldens regenerated after
  pixel-diff review confirmed only the intended `GST` additions).
- Workshop `flutter test test/workshop_clock_test.dart`: **5/5 pass**;
  `flutter analyze` clean on all touched files (both apps).
- Manual acceptance (live :8090, new build): 5x401 then lock, valid-during-lock 401;
  re-publish uses `http://localhost:8090` host, old token 404; regenerated PDF has
  **30 images** (was 2), admin == public bytes; Z and naive schedules round-trip to
  the same UTC instant (API -> DB `2026-12-20 10:00` -> UI `14:00 GST`);
  bundle serves the new QB-7 strings; dashboard screenshot confirms the banner.
- Evidence: `remediation/batch1/` (acceptance*.json, qa_e1_*.json, jobA_batch1.pdf,
  platform_dashboard_qb7 + workshop_queue_gst screenshots, cleanup.json).
- Fixture hygiene: disposable lock/tech users deleted; 2 TZ acceptance jobs
  created then cancelled.
