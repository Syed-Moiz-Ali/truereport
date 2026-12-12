# TrueReport — clean-slate end-to-end QA brief (all UIs + all APIs)

WORKDIR: `E:\syed_moiz_ali\bitlogix\truereport`
MODE: investigate + test only. Do not change product code. Test harness and evidence files only.
COMMITS: none.
REPORT LANGUAGE: English.

## 1. Outcome

Starting from a database that contains **only the platform admin**, exercise:

1. **Every route in every Flutter app** (deep link, redirect, empty state, create/edit flow, responsive widths).
2. **Every operation in the live OpenAPI document** (198 paths / 234 operations) with happy path, authorization, validation and idempotency checks.
3. The full product chain that the clean database no longer contains:
   `platform admin → workshop → workshop admin → technician → checklist/template → job → inspection → review → report → public link → delivery`.
4. Cross-cutting behaviour: i18n/RTL, data integrity, tenancy isolation, security, performance and error states.

Done means a defect register with reproducible evidence, a per-screen and per-endpoint pass/fail matrix, and a final PASS/FAIL verdict. A claimed pass without evidence is a fail.

## 2. Environment already prepared (do not redo unless resetting)

| Item | Value |
|---|---|
| API | `http://localhost:8080` (running, `dev` profile) |
| API base | `http://localhost:8080/api/v1` |
| Health | `GET http://localhost:8080/actuator/health` → `UP` |
| OpenAPI | `GET http://localhost:8080/v3/api-docs` (198 paths, 234 operations at time of writing) |
| Swagger UI | `http://localhost:8080/swagger-ui.html` |
| Database | MySQL 8.0, schema `truereport`, freshly rebuilt by Flyway (55 migrations, highest `V141`) |
| Users | **exactly one** — see below |
| Workshops / memberships / jobs / templates / evidence | **zero** |
| Baseline reference data | languages, status transitions, option sets — seeded from code, not user data |

Platform admin (only account):

```
Email:    platform@truereport.test
Password: Truereport#Local123
Role:     PLATFORM_ADMIN
Workshop: none
```

All test accounts you create must use a password that satisfies the policy: 12–128 chars, upper + lower + digit + special. Use `QaTest#2026!` unless a step says otherwise. Use unique emails per run, e.g. `qa.admin+<timestamp>@truereport.test`.

### Critical environment rules

- **Never set `DEV_SEED_ENABLED=true` against this database.** `DevDataInitializer` will try to insert `platform@truereport.test` again and fail on the unique email key. Do not run `run-backend.ps1` or `start-mysql-backend.ps1` as-is; both enable the dev seeder.
- `client/packages/auth/.env` currently points at a devtunnel. Do **not** edit it. Pass the API URL on every Flutter run:
  `--dart-define=API_BASE_URL=http://127.0.0.1:8080`
- CORS allows `http://localhost:*` and `http://127.0.0.1:*`.
- The running API uses the `fake` translation provider. For real translation tests, restart it with LibreTranslate (see §4.3).
- PDF report generation needs a Chrome/Chromium binary. If `truereport.report.chrome-path` is empty and no Chrome is found, record it as an environment blocker, not a product defect.

## 3. Skills to load before starting

Load and follow these skills in this order:

1. `repo-map` — read `docs/repo_map.md`; do not re-scan the repository blindly.
2. `playwright-e2e` — browser automation, screenshots, console/network capture, visual regression.
3. `mobile-web-test` — phone/tablet emulation for the technician and workshop apps.
4. `flutter-visual-qa` — real-font screenshots, overflow/clipping, a11y, honest critique.
5. `api-contract` — request/response shape verification against DTOs and OpenAPI.
6. `api-data-integrity` — every displayed metric traced to an endpoint and a database definition.
7. `security-review` — authn/authz, tenancy isolation, secrets, PII, input validation.
8. `debug-root-cause` — for every failure, capture the failing request and the exact code path before classifying it.
9. `web-perf` — login/list/report timings and Core Web Vitals.
10. `auto-fix-loop` — only for test harness fixes, never for product code.

Also read, but do not modify:
`docs/project_brief.md`, `docs/invariants.md`, `TEST_LOGIN_CREDENTIALS.txt`, `docs/repo_map.md`.

## 4. Start / reset / bootstrap

### 4.1 Ports and app commands

Run each app from its own directory in a separate terminal. Use these ports unless occupied; then pick the next free port and record it.

| App | Directory | Port | Command |
|---|---|---|---|
| Platform admin | `client/apps/platform_admin_app` | 8147 | `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8147 --dart-define=API_BASE_URL=http://127.0.0.1:8080 -t lib/main.dart` |
| Workshop admin | `client/apps/workshop_admin_app` | 8146 | same command with port 8146 |
| Technician | `client/apps/technician_app` | 8145 | same command with port 8145 |
| UI gallery | `client/apps/ui_gallery` | 8148 | same command with port 8148 |
| API | `server` | 8080 | already running; see §4.2 to restart |
| LibreTranslate (optional) | `tools` | 5000 | `tools\ensure-libretranslate.ps1` |

One-time: `cd client; flutter pub get`.

`client/apps/admin_app` is an empty directory and is **not** a workspace member. Do not test it; list it as not applicable.

### 4.2 Safe API start (seed disabled)

Stop the current listener on 8080, then run this in the `server` directory:

```powershell
$env:JAVA_HOME='C:\Users\sanja\jdk-25.0.5+8'
$env:DB_URL='jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8'
$env:DB_USER='truereport'
$env:DB_PASSWORD='truereport123'
$env:JWT_SECRET='IIKCjRAxRM0EzKjMi1rPIHZLLvo27SEw/TMYaGAqs7g='
$env:APP_ENCRYPTION_KEY='FkT7VyjXoZ+0Wv7lyjPBM8QYjiYFE2ZraqpAqyoSZsQ='
$env:DEV_SEED_ENABLED='false'
$env:DEV_SEED_PASSWORD=''
$env:SPRING_PROFILES_ACTIVE='dev'
$env:MANAGEMENT_HEALTH_MAIL_ENABLED='false'
$env:I18N_TRANSLATION_PROVIDER='fake'
mvn spring-boot:run
```

Wait for `Started TrueReportApplication` and `GET /actuator/health` → `UP`.

### 4.3 Real translation (optional, for i18n phases)

```powershell
tools\ensure-libretranslate.ps1
```

Then start the API with the block above but:

```powershell
$env:I18N_TRANSLATION_PROVIDER='libretranslate'
$env:LIBRETRANSLATE_URL='http://localhost:5000'
$env:LIBRETRANSLATE_TIMEOUT='30s'
```

The log must say `Content translation provider: libretranslate`.

### 4.4 Full reset back to the same baseline

Only do this if a run is corrupted. It destroys all test data.

1. Stop the API.
2. `DROP DATABASE truereport; CREATE DATABASE truereport CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;`
3. Start the API with §4.2 (seed disabled). Flyway rebuilds 88 tables.
4. Insert the platform admin:

```sql
INSERT INTO users (
  id, email, email_normalized, password_hash, display_name, status,
  platform_admin, totp_enabled, totp_secret_enc, totp_last_step,
  created_at, updated_at, version, failed_login_count, locked_until, totp_failed_count
) VALUES (
  UNHEX('01A1CA67A4E174EEA75F5E88742D2914'),
  'platform@truereport.test',
  'platform@truereport.test',
  '$argon2id$v=19$m=16384,t=2,p=1$bzKzORp3JcEpqBXLn/hxLA$vszog9QSnxhCwhK4RE+2kpQ3QBjyJTEyglKGJto9QCw',
  'Platform Admin', 'ACTIVE', 1, 0, NULL, NULL,
  UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 1, 0, NULL, 0
);
```

5. Verify `POST /api/v1/auth/login` returns `platformAdmin: true`.

The hash above is the Argon2id hash for `Truereport#Local123` and is local-dev-only. If the password policy or encoder changes, regenerate it through the application rather than guessing.

### 4.5 Bootstrap the product through its own APIs

Do this before UI tests so screens have real data. Capture every request/response.

1. **Login platform admin** → `POST /api/v1/auth/login`
   ```json
   {"email":"platform@truereport.test","password":"Truereport#Local123"}
   ```
2. **Seed the approved checklist/template** → `POST /api/v1/platform/seed/default-checklist`
   Expected: creates option sets, 6 categories, 30 items, published template `TPL-30-GCC`.
3. **Create a workshop** → `POST /api/v1/platform/workshops`
   ```json
   {"name":"QA Workshop","branchName":"QA Bay","contactEmail":"qa.workshop@truereport.test","timezone":"Asia/Dubai"}
   ```
   Save `id`.
4. **Create the workshop admin** → `POST /api/v1/platform/users`
   Required header: `Idempotency-Key: qa-create-admin-<timestamp>`
   ```json
   {"email":"qa.admin+<timestamp>@truereport.test","displayName":"QA Workshop Admin","temporaryPassword":"QaTest#2026!","role":"WORKSHOP_ADMIN","workshopId":"<workshopId>"}
   ```
5. **Log in as the workshop admin**; confirm `role` / membership resolution.
6. **Create a technician** → `POST /api/v1/workshop/technicians`
   Required header: `Idempotency-Key: qa-create-tech-<timestamp>`
   ```json
   {"email":"qa.tech+<timestamp>@truereport.test","displayName":"QA Technician","initialPassword":"QaTest#2026!"}
   ```
7. **Get a template version** → `GET /api/v1/workshop/template-versions/available`
   Use the first `versionId` (or inspect `GET /api/v1/workshop/template-versions/{versionId}`).
8. **Create a job** → `POST /api/v1/workshop/jobs`
   ```json
   {"templateVersionId":"<versionId>","customerName":"QA Customer","customerPhone":"+971500000001","customerEmail":"qa.customer@truereport.test","vehicleVin":"QATEST00000000001","vehicleMake":"Toyota","vehicleModel":"Land Cruiser","vehicleYear":2024,"vehiclePlate":"QA-1001","odometerValue":12000,"odometerUnit":"KM","transmission":"AUTOMATIC","fuelType":"PETROL","preferredLanguage":"en","scheduledAt":null,"assignedTechnicianId":"<technicianUserId>","consentGranted":true}
   ```
   Confirm exact field names against `CreateJobRequest` / Swagger before sending.
9. **Second workshop + admin + technician** for tenancy tests. Create at least two technicians in workshop A so assignment/unassignment can be tested.
10. Save a bootstrap fixture file (IDs, emails, tokens) under `docs/evidence/qa-<date>/fixtures.json`. Refresh tokens as needed; access TTL is 168h in dev.

## 5. Test matrix

Each phase ends with a STOP GATE. Do not start the next phase until the gate evidence exists.

### Phase A — API contract and authorization sweep

1. Download `/v3/api-docs` and build a matrix of every path + method (expect 198/234; record the actual counts).
2. For **every** operation, attempt and record:
   - unauthenticated → `401` (exceptions: `/api/v1/auth/login`, `/api/v1/auth/refresh`, `/api/v1/auth/2fa/*` as applicable, public report `/r/*` and `/report/*`, `/api/v1/delivery/webhooks/{provider}`, `/actuator/*`, `/v3/api-docs`, Swagger UI).
   - wrong role → `403` (platform token on workshop/technician endpoints; workshop token on platform endpoints; technician token on admin endpoints).
   - happy path with a valid fixture → documented `2xx` and body shape.
   - invalid payload / missing required field / bad UUID / out-of-range value → `400` with `application/problem+json` and a stable error code.
   - not-found / other-workshop resource → `404` (or the documented neutral response), never another tenant's data.
3. For operations with `Idempotency-Key`, send the same key twice and prove the second call does not duplicate state; send a different key and prove a new resource is created.
4. Verify response conventions: UTC ISO timestamps, UUID/ULID formats, `non_null` omission, pagination/sort/filter boundaries, no stack traces, no internal class names.
5. 2FA: enroll → confirm → verify → recovery codes → disable/change on a **disposable** account. Use a TOTP implementation (e.g. `pyotp`/`otplib`). If unavailable, record the exact blocker.
6. Auth lifecycle on a disposable account: login, refresh, logout, logout-all, change-password, old-token rejection, lockout after repeated bad passwords (if implemented).
7. Webhook: `POST /api/v1/delivery/webhooks/{provider}` with valid/invalid `X-Delivery-Signature`; verify dedupe by provider + eventId.
8. Public report aliases: `/r/{token}` and `/report/{token}`, unavailable token, revoked token, photo/video/PDF/vehicle-photo variants.

### Phase B — Platform admin app (every route) + platform APIs

Routes to cover (enumerate again from `platform_router.dart`; redirects must land on the stated target):

```
/signin
/dashboard
/workshops
/workshops/new
/workshops/:id
/workshops/:id/details
/checklist
/checklist/items
/checklist/items/new
/checklist/items/:id/edit
/checklist/categories
/checklist/option-sets
/checklist/health
/configuration
/configuration/statuses
/configuration/enums
/configuration/dropdowns
/configuration/transitions
/configuration/translations
/reports
/reports/document-types
/profile
/profile/languages
/settings
/settings/languages
/audit-log
/master-library
/master-library/categories
/master-library/option-sets
/master-library/new
/master-library/:id/edit
/config-health
/document-types
/languages
/data-catalogues
/equipment
```

For each route:

- Load directly while signed out → sign-in redirect, no crash, no console exception.
- Load while signed in → correct screen, correct title, no infinite spinner.
- Exercise the page's primary action(s): create/edit/retire/publish/reorder/review/approve/filter/search/paginate/export.
- Verify empty state on missing data. Seed the checklist first, then verify populated states.
- Verify every number on the dashboard/health/coverage screens against the API and SQL (see Phase F).
- Capture a screenshot at `1440x900` and `390x844`. Platform admin is desktop-first; still record mobile breakage as a finding, not a blocker unless content is unusable.
- Capture browser console errors and failed network requests per route.

Platform API groups that must be exercised through the UI **and** directly:

`auth`, `platform` (hierarchy, workshops, users), `platform/master` (categories, items, versions, reasons, equipment, dropdowns, guide images), `platform/master/option-sets`, `platform/master/templates`, `platform/document-types`, `platform/dashboard`, `platform/overview`, `platform/i18n`, `platform/i18n/content`, `platform/i18n/glossary`, `platform/governance`, `platform/seed`, `platform/deliveries`, `reference`, `i18n`, `i18n/ui-messages`.

Destructive calls (`retire`, `publish`, `deprecate`, `deactivate`, `disable`) must use disposable fixtures. Never deactivate the only workshop or disable the only workshop admin. Verify expected `409` for last-admin protection.

### Phase C — Workshop admin app (every route) + workshop APIs

`admin_router.dart` exposes `/signin`, `/workshop`, `/unauthorized`; the rest of the navigation lives inside `WorkshopAdminHomePage`. Enumerate every destination from `client/apps/workshop_admin_app/lib/src/features/**` and the home shell, then test each section:

- Sign in as the workshop admin created in §4.5.
- Dashboard/home KPIs and recent jobs.
- Jobs: list, search, status filters, pagination, counts, create, detail, edit, assign/unassign, cancel, consent.
- Templates: available versions, detail, draft/publish/retire, preview.
- Reports: review queue, document types, report generation/retry, public link, QR, documents, PDF download.
- Staff: list, create technician, password reset.
- Settings/profile, language, sign out.
- Unauthorized route and wrong-role redirect.
- Cross-workshop isolation: workshop B admin must not see or mutate workshop A jobs, staff, reports or links.
- Negative: technician token cannot open admin screens; direct URL with no token redirects.

Capture screenshots at `1440x900` and `390x844`, plus `1024x768` for the job detail/review screens.

### Phase D — Technician app (every route) + technician APIs

Routes from `technician_router.dart`:

```
/signin
/jobs
/jobs/:id
/jobs/:id/items/:itemCode
/jobs/:id/summary
/jobs/:id/signature
/jobs/:id/completed
/profile
/sync
/sync/conflicts/:id
/unauthorized
```

For each route, test deep link, sign-in redirect, empty state, populated state and back navigation. Then complete one job end to end:

1. Login as the technician → assigned job appears.
2. Open the job → checklist categories/items load.
3. For every item: set a valid result; add notes; for safety-critical items attach required evidence.
4. Evidence: `POST .../evidence/init`, `PUT .../evidence/{id}/content` with a real image (use a repo PNG or generate one), `POST .../evidence/{id}/complete`, then `GET .../content`. Verify MIME, size, hash, thumbnail.
5. Measurements and issue values: valid, boundary and invalid ranges.
6. Summary → review blockers/warnings. Prove submission is blocked while a required item/evidence/signature is missing.
7. Signature → `POST .../signature` with a base64 signature image; verify signer name, method and hash.
8. Complete → `POST .../complete`; verify status, score, grade and safety cap.
9. Offline/sync: use Playwright `context.setOffline(true)`, edit items, make mutations queue, go online, verify `POST .../sync` applies them and conflicts surface on `/sync/conflicts/:id`. Verify idempotent replay does not duplicate.
10. Vehicle photo: POST, PUT content, complete, GET content, DELETE.
11. Verify mobile at `390x844` and tablet at `1024x768`: no overflow, no clipped rail, sticky actions reachable, tap targets ≥ 44px.
12. Run `flutter-visual-qa` checks: real fonts, overflow stripes absent, semantics labels, contrast.

### Phase E — Review → report → public link → delivery

1. Workshop admin opens the submitted job's review; verify findings, evidence thumbnails, blockers and warnings match what the technician entered.
2. Reject path: reject with a reason on a second job, verify technician sees the returned state and can resubmit.
3. Approve path: approve the first job; verify status transitions and audit entries.
4. Publish: publish the checklist; verify immutable snapshot, status, timestamps and version.
5. Report: `GET /api/v1/workshop/jobs/{id}/report`, `GET .../report/pdf`; verify PDF opens, contains the customer/vehicle/items/score, and matches the UI data. Capture the artifact (or the blocker if Chrome is absent).
6. Public link: `POST .../public-link`, open `/r/{token}` in a signed-out browser; verify photos, videos, PDF and vehicle photo. Rotate and revoke the link; revoked/rotated tokens must not expose data.
7. QR: `GET .../jobs/{id}/qr` returns a scannable image whose payload is the public URL.
8. Delivery: `POST .../deliveries`, verify fake provider behaviour (`truereport.delivery.fake-enabled=true`), retry, and `GET /api/v1/platform/deliveries`. Do not send to real recipients.
9. Platform admin: dashboard/overview counts, audit log entries for every action above, delivery list, config health.

### Phase F — Cross-cutting checks

**Data integrity** (`api-data-integrity`)
- For every KPI/count/badge on every dashboard: trace screen → DTO → controller → service → table. Record the SQL used.
- Cross-check: workshop job counts vs `GET /jobs/counts` vs filtered lists vs `SELECT status, COUNT(*)`.
- Cross-check platform dashboard/overview vs the same tables.
- Flag any contradiction (for example Active 23 while New 34 and Ready 45), any number with no endpoint, and any status not in the reference taxonomy.

**i18n / RTL**
- Switch language in each app. Verify UI messages load from `/api/v1/i18n/ui-messages/{client}/bundle`, no raw keys, no English leakage where a translation exists.
- With LibreTranslate running: request a translation, approve/reject it in the platform desk, verify the approved bundle changes.
- Test Arabic/RTL if the language is active: direction, mirrored layout, no clipped text.

**Security** (`security-review`)
- Authorization matrix: unauthenticated / platform / workshop admin / technician against all endpoint groups.
- Tenancy: cross-workshop IDOR attempts on jobs, staff, reports, links, deliveries, documents, notifications.
- JWT: tampered signature, expired token, wrong audience/issuer, refresh rotation/reuse.
- Input: SQL-injection-shaped strings, XSS payloads in names/notes/captions, oversized uploads, path traversal in filenames.
- PII: verify no plaintext phone/email/VIN in logs or API responses where the contract says masked/encrypted.
- Secrets: no `JWT_SECRET`, `APP_ENCRYPTION_KEY`, SMTP or S3 credentials in client bundles, logs or error bodies.

**Performance** (`web-perf`)
- Login, dashboard, job list, job detail, review, report PDF: record TTFB, LCP, INP, CLS and total requests.
- Large-list behaviour: create/paginate at least 60 jobs; verify paging, memory and render time.
- API latency for list/detail/report endpoints; record p50/p95 for 20 runs.

**Error and empty states**
- Every list: empty state, loading, error, retry.
- Every form: required-field, format, range, duplicate, server-error mapping.
- Kill the API during a screen load: verify a human-readable error and retry, no white screen.
- 404 route, unauthorized route, revoked link, missing evidence.

## 6. Evidence rules

Write everything under `docs/evidence/qa-<YYYY-MM-DD>/`:

```
fixtures.json                 IDs, emails, tokens (redact tokens in the report)
screenshots/<app>/<route>__<width>.png
har/<phase>/<name>.har
console/<app>__<route>.log
api/<phase>/<method>__<path>.json   request + response + status
sql/<metric>.txt                    query + result used for each KPI
defects.md
report.md
```

Rules:

- A screenshot must show the real UI and real data; no mockups.
- For every failure, capture: URL, viewport, steps, expected, actual, console error, failing request/response, severity.
- Redact bearer tokens and passwords from saved evidence.
- If a step cannot run, write `BLOCKED` plus the exact reason and what you tried. Never mark it PASS.

## 7. Severity

| Severity | Definition |
|---|---|
| S1 Blocker | Cannot sign in, data loss/corruption, cross-tenant exposure, privilege escalation, report/public link leaks PII, app unusable |
| S2 Major | A core flow is broken or a number is wrong/contradictory; no workaround |
| S3 Minor | Flow works with a workaround; validation/empty-state/error-handling gap |
| S4 Cosmetic | Visual/typography/spacing issue with no functional impact |

## 8. Acceptance criteria

1. 100% of routes in the four apps visited and recorded; redirect/unauthorized behaviour verified.
2. 100% of OpenAPI operations attempted; the matrix has one row per path + method.
3. All five flows complete on the clean database: bootstrap, job lifecycle, review/report, public link, delivery.
4. Cross-tenant and wrong-role attempts denied on every resource group.
5. Every displayed KPI traced to SQL and consistent with its endpoint; zero unexplained contradictions.
6. Evidence exists for every PASS and every FAIL.
7. `defects.md` contains no untriaged S1/S2; every S1/S2 has a reproduction.
8. Final verdict is PASS only if no S1 or S2 remains open.

## 9. Final report format

```
# QA report — <date> — <commit/working tree>

## Verdict
PASS / FAIL — one sentence.

## Coverage
| App | Routes | Tested | PASS | FAIL | BLOCKED |
...

| API group | Operations | Tested | PASS | FAIL | BLOCKED |
...

## Defects
| ID | Sev | Area | Title | Repro | Evidence |
...

## Data integrity
| Metric | Screen | Endpoint | SQL result | Match? |
...

## Security
...

## Performance
...

## Environment / blockers
...

## Gaps and assumptions
...
```

## 10. Stop gates

After each phase:

1. Paste the coverage counts and evidence paths.
2. List every failure with severity and the failing request.
3. State what is blocked and why.
4. Do not start the next phase until the current phase's evidence is on disk.
5. Never modify product code to make a test pass. If a test harness needs a fix, keep it under `tools/qa/` and say so.
6. Never run `DEV_SEED_ENABLED=true`, never send real email/phone deliveries, never deactivate the only workshop or disable the only admin.
