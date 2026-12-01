# QA report — 2026-11-30 — Phase A gate (commit 4f7ccfb+WT)

## Verdict (Phase A only)
Phase A CONDITIONAL PASS — no S1/S2 open; 4× S3/S4 observations recorded. Full verdict pending Phases B–F.

## Coverage — Phase A

| Check | Operations | Tested | PASS | FAIL | BLOCKED |
|---|---|---|---|---|---|
| OpenAPI paths/ops enumerated | 198 paths / 234 ops (matches brief) | 234 | 234 attempted | 0 | 0 |
| Unauthenticated → 401 | 229 guarded | 229: 225×401, 4×400* | 225 | 0 | 0 (5×200 are public i18n reads, QA-A6) |
| Wrong-role → 403/404 | 234 | 234: 199×403, 13×404 neutral, 14×200-by-design†, 8×other‡ | 212 | 0 | 0 |
| Happy path w/ fixture | 12 spot checks | 12 | 12 | 0 | 0 |
| Validation (bad UUID/missing/invalid) | 4 | 4 (404 neutral + 422 problem+json) | 3 | 0 | 1 obs (QA-A2 pagination) |
| Idempotency same-key replay | 2 (create user, create job) | 2 | 2 (same id returned) | 0 | 0 |
| Auth lifecycle (login/refresh/logout/reuse) | 4 | 4 (200/204/401-after-logout) | 4 | 0 | 0 |
| 2FA lifecycle | 5 steps | 2 | 0 | 0 | 3 BLOCKED (QA-A3: tech 403, admin 409 TOTP_DISABLED) |
| Webhook sig invalid/missing | 2 | 2 (401/400) | 2 | 0 | dedupe partial (no secret) |
| Public aliases `/r/*` `/report/*` | 4 | 4 (404 invalid, 200 `/unavailable`) | 4 | 0 | 0 |
| Tenancy (cross-workshop) | 4 | 4 (404 neutral + scoped lists) | 4 | 0 | 0 |
| Response conventions | 3 | 3 (no stack trace, problem+json codes, UTC-ambiguous ts) | 2 | 0 | 1 obs (QA-A1) |

\* 4×400 unauthenticated are endpoints requiring headers/body (fail validation before auth — acceptable, no leak).
† 14×200 "wrong-role" are `/auth/me`, i18n reads, and platform-visible workshop read — by-design shared reads (probe artifact, verified individually).
‡ 204/409/422 on wrong-role probes are state-dependent (logout, TOTP flag, validation) — no data leaked.

## Bootstrap (product APIs only, no seeder)
- `POST /auth/login` (platform) → 200; `POST /platform/seed/default-checklist` → 200 (`created:127, skipped:3`)
- Workshop A + admin A (idempotent replay same key → same user) + login; tech A1 + A2; `template-versions/available` → `TPL-30-GCC` v1, 30 items
- Job create with brief VIN → 422 `VIN_INVALID` (QA-A5); retry `1HGBH41JXMN109186` → 201 `ASSIGNED` (`JOB-752364E6`)
- Workshop B + admin B + tech B; tech A1 login. Fixture: `fixtures.json` (tokens redacted).

## Defects (Phase A)
See `defects.md`: QA-A1 (timestamps, S3), QA-A2 (pagination, S3), QA-A3 (2FA roles/TOTP_DISABLED, S3 BLOCKED-partial),
QA-A4 (lockout policy, S4), QA-A5 (brief VIN, S4 brief-fix), QA-A6 (public i18n, S3 confirm). No S1/S2 open.

## Data integrity (spot)
| Metric | Screen/Endpoint | SQL result | Match? |
|---|---|---|---|
| users total 8 | — | `users_total` 8 (1 platform + 2 admins + 5 techs) | YES |
| workshops 2 | `GET /platform/workshops` → 2 | `workshops_total` 2 | YES |
| jobs assigned 1 | `GET /workshop/jobs/counts` → assigned:1 total:1 | `platform_jobs_by_status` DRAFT:1 ASSIGNED:1 | PARTIAL — extra DRAFT row needs owner explanation (Phase F) |
| seed TPL-30-GCC | `template-versions/available` → 30 items | `platform_templates` 1, `platform_template_versions` 1 | YES |

## Security (Phase A slice)
Unauth 401 on 225/229 guarded ops; wrong-role 403/404 on 212/213 guarded; cross-tenant job access neutral-404 with scoped lists;
tampered/malformed JWT → 401; no stack traces; tokens/passwords redacted from evidence. Full matrix in `api/phase-a_matrix.csv`.

## Performance
Not measured in Phase A (Phase F).

## Environment / blockers
API `http://localhost:8080` (dev, fake translation) UP; DB clean + bootstrap as above; `DEV_SEED_ENABLED` never set;
PDF/Chrome, LibreTranslate, and webhook signing secret untouched (Phase E/F). 2FA full lifecycle blocked by `TOTP_DISABLED`/role 403 (QA-A3).

## Gaps and assumptions
- 234-op happy-path per-operation coverage NOT claimed: sweep proves auth boundaries + conventions; per-endpoint happy paths continue in Phases B–E through the UIs.
- 2FA full lifecycle, webhook dedupe-with-valid-signature, and lockout threshold need owner input.
- Evidence: `api/phase-a/` (per-call JSON), `api/phase-a_matrix.csv`, `api/phase_a_results.csv`, `api/openapi_2026-11-30.json`, `sql/*.txt`, `fixtures.json`, `defects.md`.

## Gate request
Phase A evidence on disk. Awaiting approval to start Phase B (platform admin app routes + UI).
