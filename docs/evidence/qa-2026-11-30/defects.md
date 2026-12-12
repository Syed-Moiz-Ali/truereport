# Defects — Phase A (2026-11-30)

Status key: OPEN / BLOCKED (env) / BY-DESIGN? (needs owner confirm).
No product code changed. All evidence under `docs/evidence/qa-2026-11-30/`.

| ID | Sev | Area | Title | Repro | Evidence | Status |
|---|---|---|---|---|---|---|
| QA-A1 | S3 | API conventions | Timestamps lack zone designator (`2026-11-30T07:46:36.833180`, no `Z`/offset); dashboard `generatedAt` wall-clock differs from job `createdAt` (~4h skew suggests mixed UTC/local zones) | `GET /api/v1/workshop/jobs/{id}` → `createdAt`; `GET /api/v1/platform/dashboard` → `generatedAt` | `api/phase-a/GET__happy_job_detail.json`, `api/phase-a/GET__convention_dashboard_ts.json` | OPEN |
| QA-A2 | S3 | API validation | Negative/oversized pagination accepted (`?page=-1&size=99999` → 200 with data, no clamp/400) | `GET /api/v1/workshop/jobs?page=-1&size=99999` as workshop admin → 200 | `api/phase-a/GET__val_bad_pagination.json` | OPEN |
| QA-A3 | S3 | Auth/2FA | `POST /api/v1/auth/2fa/enroll` → 403 FORBIDDEN for TECHNICIAN role; admins get 409 `TOTP_DISABLED`. Full enroll→confirm→verify→recovery lifecycle not completable in this env | Login as technician → `POST /auth/2fa/enroll {}` → 403; as admin → 409 `TOTP_DISABLED` | `api/phase-a/POST__2fa_enroll.json`, `POST__2fa_confirm_wrong.json` | OPEN (needs owner: by-design role restriction? TOTP flag?) |
| QA-A4 | S4 | Auth | No lockout after 6 consecutive bad passwords on disposable account (all 401, account still usable). If lockout is implemented, threshold > 6 or not enabled in dev | 6× `POST /auth/login` wrong password → all 401 | `api/phase-a/POST__lockout_6th_bad.json` | OPEN (confirm expected policy) |
| QA-A5 | S4 | Brief/test-data | Brief §4.5 example VIN `QATEST00000000001` rejected (`VIN_INVALID`, contains `Q`); used `1HGBH41JXMN109186` instead. Product behavior correct (422 + `problem+json`) | `POST /api/v1/workshop/jobs` with brief VIN → 422 `VIN_INVALID` | `api/phase-a/POST__workshop_create_job_A1.json` | OPEN (brief fix, not product) |
| QA-A6 | S3? | API convention | 5 public `GET` i18n bundle/manifest endpoints return 200 unauthenticated (by design for login screens, but confirm no PII/key leakage in catalogs) | `GET /api/v1/i18n/ui-messages/{client}/bundle` without token → 200 | `phase-a_matrix.csv` (5 `OPEN` rows) | OPEN (confirm by-design) |

Notes:
- `page=-1` behavior, timestamp zones, and 2FA role matrix need backend-owner confirmation before Phase F closes them.
- Webhook dedupe (same provider+eventId twice with valid signature) not proven: no signing secret available; recorded partial.
- No S1/S2 open. No stack traces in error bodies (checked 404 shape). Tenancy neutral-404 verified for jobs (adminB/techB → 404, scoped lists empty/correct).
