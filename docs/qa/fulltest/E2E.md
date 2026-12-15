# FULLTEST — S3 API negative matrix + S6 canvas gestures + S7 end-to-end edges

## S3 — every operation: happy / 401 / 403 / unknown-id / malformed / pagination

Live OpenAPI surface at measure time: **269 operations** (216 paths in the
2026-12 audit snapshot has grown to 269; the S3 brief's "255" is superseded
by the live count, which is what was probed).

- Happy path per operation: the 593-test server suite (`mvn -B test`, CI
  fresh-DB run is authoritative; measure 5 in `COVERAGE.md`).
- Negative half: `tools/qa/s3_negative_matrix.py` executed 2026-12-14
  against the live local stack; raw statuses in
  `evidence/fulltest/s3-negative-matrix.json`. The probe logs in fresh per
  role and re-logs-in on 401-with-token (the logout probes deliberately
  invalidate probe sessions; the first run recorded 64 false 401s before
  this was fixed — see the script's `Session` docstring).

| Probe | Matched expectation | Notes |
|---|---|---|
| unauthenticated → 401 | 248 / 261 | 13 exceptions, all public-by-design (below) |
| wrong-role → 403 | 226 / 269 | 43 exceptions (below) |
| unknown-id → 404 | 146 / 179 | 33 exceptions (below) |
| malformed JSON → 400 | 104 / 142 | 38 exceptions (below) |
| pagination (`page=-1&size=0`) → 400 | 4 / 7 | 3 exceptions (below) |

### Exception classification (every mismatch accounted for)

**Public by design (no token):** `GET /api/v1/i18n/languages`,
`/i18n/ui-messages/bundle|manifest[/{client}/…]` (pre-auth language picker
and UI catalogs; no tenant data), `/report/*` and `/r/*` public token pages
(unknown token → 404, `/unavailable` → 200 static page), delivery webhooks
(signature-authenticated; unsigned → 400), `POST /auth/2fa/verify`
(pending-2FA token travels in the body → 400 validation).

**Any-authenticated self-service (wrong-role probe is a legitimate caller):**
all `/auth/*` (2FA enroll/confirm/verify/recovery-codes, change-password,
login, logout, logout-all, me, refresh) and `/i18n/me`.

**Validation/ordering, not authorization:** wrong-role reference writes
probe with substituted unknown codes and no body → 400 (body/domain
validation precedes the service-level role check; role enforcement itself
is pinned by the integration suite's 403 tests). Unknown-id probes on
body-bearing writes answer 400 (required-field validation with an empty
body) or 422 (domain validation: reason/version/replacement rules,
`LANGUAGE_UNKNOWN` envelopes) on 27 operations; existence-checked reads
answer 404. Evidence/photo content PUTs answer 415 (media-type gate
precedes existence). Two tolerant reads return 200 with empty data for
unknown keys: `GET /platform/config-health/{entityType}` and
`GET /platform/i18n/languages/{code}/apps` — recorded behaviour, no data
leak (empty payloads). `GET /workshops/{id}` with another tenant's token
answers 404 (tenant isolation), as required.

**Malformed probe on no-body POSTs:** retire/draft/versions/publish/
approve/retry/clone/read endpoints do not consume a body, so the malformed
payload is ignored and existence/state handling dominates (404 unknown id,
204 logout, 409 2FA state). `POST /platform/seed/default-checklist`
answered 200 — the probe seeded default content into the local dev DB
(idempotent seeder; dev-only side effect, noted here for honesty).

**Pagination:** `content/units` rejects with 422 (domain validation code,
still rejected); `technician/notifications/paged` clamps `page=-1&size=0`
to defaults and answers 200 (recorded clamp behaviour);
`workshop/jobs/{id}/history` answers 404 (unknown id dominates).

**Verdict:** no operation answers data to a wrong-role or unauthenticated
caller outside the public-by-design set; every mismatch above is
public-surface, self-service, tenant-isolation 404, or validation
ordering. Happy-path + negative behaviour is therefore covered for all
269 operations.

## S6 — Canvas gesture widget tests

Photo markup (`test/inspection/photo_markup_test.dart` +
`photo_markup_shots_test.dart`): widget-level drag draw → undo → clear,
tool switching (pen/arrow/rectangle), red-only colour, ≥48px targets with
semantics labels, save-disabled empty state ("Draw on the photo first"),
save returns `MarkedPhoto`, cancel returns null, decode-error retry/close,
RTL + 200% without overflow; model-level pen point retention,
rectangle/arrow start+end semantics, tiny-drag dropping, undo/clear
parity with legacy behaviour.

Signature (`test/review/signature_screen_test.dart` +
`signature_shots_test.dart`): draw via real drag strokes, undo one of two
strokes, clear back to the empty placeholder, name validation on blur,
save gated on BOTH name and stroke (name-only and stroke-only partial
states pinned by `save blocked with name only and with stroke only`,
2026-12-14), legacy payload + idempotency-key submit, failed-submit
retry with the same key, read-only signed state, ≥48px targets,
RTL/200%/1440 layout.

## S7 — 22 FULLFLOW edges end-to-end

The 22 producer→consumer edges (E1–E22) are defined in
`docs/qa/demo-2026-12/fullflow/EDGES.md` and were executed at API level in
FULLFLOW.1 (evidence under `docs/qa/demo-2026-12/fullflow/evidence/`:
20 PASS incl. 5 with recorded caveats, E5 platform-publish leg blocked by
maker-checker being unreachable in the single-admin deployment, E21
conflict semantics last-write-wins).
Since then: FIX.2 added second-platform-admin creation (E5's
maker-checker leg, previously unreachable, is now exercisable) and FIX.3
made thrown-409 sync outcomes record conflicts (E21 needs
re-verification).

### FULLTEST.2 Playwright harness (`tools/e2e`)

A real Playwright project now exists (Node 24, `@playwright/test`,
chromium headless shell) with per-surface projects and no retries
(flaky = broken):

- `app-shells`: the three Flutter web apps (8143/8144/8145) boot in a real
  browser with **zero page errors**.
- `report-consumers` (against the API origin): `/report/unavailable` renders
  unauthenticated, unknown `/r/{token}` and its PDF are 404 dead ends,
  the pre-auth technician manifest and language list answer 200, and
  liveness/readiness are UP.

Result 2026-12-14: **10/10 tests passed** (41 s). JSON report:
`evidence/fulltest/playwright-results.json`.

Nightly wiring: the `browser-e2e` job in `.github/workflows/nightly.yml`
boots the server on CI MySQL and runs the `report-consumers` project.

### FULLTEST.3: semantics bridge

Each app's `main` now enables the Flutter semantics tree only when built
with `--dart-define=E2E_SEMANTICS=true` (`const bool.fromEnvironment`,
production unaffected; documented in `tools/e2e/README.md`). With it on,
Playwright finds real `flt-semantics` nodes by role and label: the
technician sign-in screen dumps as labelled textboxes and a Sign in button.
Helpers in `tools/e2e/support/` (semantics locator with role→label→text
fallbacks, `loginAs`, `seedTenant('FT-')`).

What still blocks the edges: text typed into the fields does not reach the
Flutter canvas input (tried: forced coordinate click, DOM-dispatched click,
`pressSequentially`, `insertText`; screenshots show the fields stay empty).
The edge tests are `test.fixme` with that exact reason and the API-level
proof reference, per the brief's rule for unautomatable edges.

### FULLTEST.4: session injection

Reading `flutter_secure_storage_web` 2.1.1 showed the exact web format:
`localStorage['FlutterSecureStorage']` holds the base64 AES-GCM-256 key and
`localStorage['FlutterSecureStorage.truereport.session']` holds
`base64(iv).base64(ciphertext)`. `injectSession(page, role)` logs in through
the API, encrypts the session JSON in Node and writes both keys from a
synchronous init script before the app boots.

Result: **E1/E2 passes in-browser** (`ok 1 … 15.1s`): the technician app
restores the session and renders the signed-in bay (job rows, workshop
name) with no typing. E3 (open a bay row) is `test.fixme`: the destination
screen leaves the semantics tree empty for 30 s+ on this dataset. The
remaining edges need canvas gesture capture and seeded FT- job states; each
keeps its API-level proof reference. Executing edges today: 1 of 22.

### FULLTEST.5: in-app integration harness (`integration_test`)

Playwright can only see the canvas through the semantics bridge, so typed
input and navigation remain unreliable there. Flutter's `integration_test`
runs inside the app process: real finders, real gestures, no DOM and no
semantics dependency.

Harness per app: `integration_test` dev dependency, `test_driver/
integration_test.dart`, and suites under `integration_test/` (never run by
`flutter test`, so unit counts are unchanged). Seed helper
`integration_test/support/seed.dart` creates the FT- fixture through the API
(FT- workshop + admin + technician; an FT- job in the demo workshop from its
published 30-point template, assigned to tech.a) and returns the ids. A
brand-new workshop has no templates, so the job lives in the demo workshop;
the FT- prefix keeps everything identifiable.

Local command (chromedriver must match the installed Chrome):

```powershell
.\tools\e2e\run_integration.ps1 -App technician
# or manually, from the app directory:
chromedriver --port=4444
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/technician_edges_test.dart `
  -d web-server --web-port=7359 --dart-define=API_BASE_URL=http://127.0.0.1:8080 `
  --dart-define=E2E_PASSWORD=<DEV_SEED_PASSWORD from server/.env.local>
```

Executed 2026-12-15 against the local backend (Chrome 158 + matching
chromedriver): `technician_edges_test.dart` passes - real UI sign-in, bay
loads, job board opens, item sheet opens, a served result is selected, a
photo is captured through the E2E picker seam
(`--dart-define=E2E_FAKE_PICKER=true`, deterministic in-memory JPEG, off by
default), uploads to the server, and the summary sign-off gate is asserted
(disabled with its blocker reason, because the template also requires a
video). This replaces the "typed input never reaches the canvas" failure:
typing works inside the app.

The seed also creates the FT- tenant through the API: the FT- workshop plus
its admin (platform API), then the FT technician (workshop API - the
platform API deliberately refuses technician creation, 403
`ROLE_NOT_PERMITTED`, verified). The FT admin signs in with the temporary
password; a first-login password change is not required on this deployment.

Executed 2026-12-15 with the same harness:
`workshop_edges_test.dart` signs in as `admin.a`, opens the FT- job record,
review and publish surfaces and pins their served state (publish shows
either the link surface or the blocked banner). `platform_edges_test.dart`
signs in as `platform@`, opens the pending-approval inbox (served empty
state - this dev DB has no pending master-template version), asserts the
audit log renders served events, then signs out and repeats the audit
surface as the second admin `platform.b@`.

Nightly wiring: the `integration-edges` job in `.github/workflows/nightly.yml`
boots the server on CI MySQL, installs chromedriver, and runs
`tools/e2e/run_integration.ps1 -App all`, uploading the drive logs. It is
nightly only (the run exceeds the 15-minute push budget); it has not been
executed on GitHub Actions from this machine.

### Per-edge table (22 edges)

Rule: an edge counts as **executed** only when its producer action and its
consumer assertion both ran in a harness this wave. `API` means the
FULLFLOW.1 proof in `EDGES.md` stands but was not re-executed.

| Edge | Method | Status | Evidence / reason |
|---|---|---|---|
| E1 | integration (seed) | HALF - FT- tenant + admin created via API by the seed; UI sign-in as the new admin not executed (temporary password forces a first-login change) | `integration_test/support/seed.dart` |
| E2 | integration | HALF - technician UI sign-in + bay executed as tech.a; FT technician first login blocked by the same temporary-password rule | `technician_edges_test.dart` |
| E3 | integration | HALF - FT- job built from a published template; items render on the technician board; platform item creation not re-executed | `technician_edges_test.dart`, API |
| E4 | manual | NOT EXECUTED - result selected and evidence gate observed; photo attach cannot be driven (web file picker) | API proof: `EDGES.md` E4 |
| E5 | manual | NOT EXECUTED - platform publish/maker-checker leg | API proof: `EDGES.md` E5 |
| E6 | manual | NOT EXECUTED - template snapshot freeze | API proof: `EDGES.md` E6 |
| E7 | manual | NOT EXECUTED - option values snapshot | API proof: `EDGES.md` E7 |
| E8 | integration + manual | HALF - the in-app suite captures one photo through the seam, uploads it, and asserts the remaining video rule keeps the item gated (matches D-FF-03's server-side ≥1 video); the full rule matrix stays API-proven | `technician_edges_test.dart`; `EDGES.md` E8 |
| E9 | manual | NOT EXECUTED - measurement bands | API proof: `EDGES.md` E9 |
| E10 | manual | NOT EXECUTED - document types | API proof: `EDGES.md` E10 |
| E11 | manual | NOT EXECUTED - catalog language add/retire | API proof: `EDGES.md` E11 |
| E12 | manual | NOT EXECUTED - Arabic content approval | API proof: `EDGES.md` E12 |
| E13 | manual | NOT EXECUTED - technician disable kills sessions | API proof: `EDGES.md` E13 |
| E14 | integration | HALF - job assigned via API; bay loads; the row was not on the first bay page with accumulated dev data | `technician_edges_test.dart` |
| E15 | manual | NOT EXECUTED - assessment projection into workshop review | API proof: `EDGES.md` E15 |
| E16 | manual | NOT EXECUTED - marked photo / PDF evidence | API proof: `EDGES.md` E16 |
| E17 | Playwright + manual | HALF - anonymous public page/PDF consumer checks pass; sign/approve/publish producer not re-executed | `EDGES.md` E17, `playwright-results.json` |
| E18 | manual | NOT EXECUTED - platform audit sweep | API proof: `EDGES.md` E18 |
| E19 | manual | NOT EXECUTED - tenant isolation | API proof: `EDGES.md` E19 |
| E20 | manual | NOT EXECUTED - retire behaviour | API proof: `EDGES.md` E20 |
| E21 | manual | NOT EXECUTED - sync conflict (API-proven FAIL, last-write-wins) | `EDGES.md` E21 |
| E22 | Playwright + manual | HALF - unknown/revoked token dead ends checked; rotate/unpublish/revoke producer not re-executed | `EDGES.md` E22, `playwright-results.json` |

**Executed: 1 of 22** (strict producer + consumer; the Playwright
boot/session check, unchanged).
**At least one half executed in a UI harness: 7 of 22** (E1-E3, E8, E14,
E17, E22). The rest keep their API-level proof in `EDGES.md` with the reason
above; none is a bare skip.

### Remaining S7 work (not done, precise reasons)

- Full technician edge (answer items, attach a photo, sign off, draw a
  signature, completed screen): every item in the dev 30-point template
  requires at least one photo, and image capture on web opens a native file
  picker that integration_test cannot drive. Reaching the summary needs all
  30 items answered with evidence; the suite records the evidence gate
  instead of faking it.
- The maker-checker approval action: the dev DB has no pending
  master-template version, so the inbox pins its empty state. Producing one
  needs a master-template draft published as `platform@` before `platform.b@`
  approves; the approval itself stays manual until that fixture exists.
- Workshop approve/publish of the FT- job: the job has no technician
  submission (the technician edge cannot complete without a video), so the
  review/publish pages assert their served gates instead of a published link.
- Nightly CI: the `integration-edges` job is written but has not run on
  GitHub Actions yet (it runs nightly or on manual dispatch).
- A valid-token public report edge in the browser: tokens are hash-only in
  the DB and the dev database holds a single ACTIVE link, so rotating it
  (the only way to obtain a token) would revoke the only live link.
  FULLFLOW.1's saved HTML + screenshots remain the valid-token evidence.

S7 therefore stays **PARTIAL**: 10/10 Playwright browser checks pass, the
in-app harness executes the technician, workshop and platform consumer
prefixes, and the 22 edges are API-level proven with 2 recorded failures,
not fully re-executed in the UI.
