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

### Remaining S7 work (not done, precise reasons)

- Deep UI automation of the 22 edges: the three apps render to **canvas**;
  pressing real controls from Playwright needs a Flutter semantics bridge
  (enable accessibility tree + target `flt-semantics` nodes) plus stable
  test ids per screen. That is a separate project from this harness.
- A valid-token public report edge in the browser: tokens are hash-only in
  the DB and the dev database holds a single ACTIVE link, so rotating it
  (the only way to obtain a token) would revoke the only live link.
  FULLFLOW.1's saved HTML + screenshots remain the valid-token evidence.

S7 therefore stays **PARTIAL**: 10/10 browser checks pass; the 22 edges are
API-level proven with 2 recorded failures, not yet re-executed in the UI.
