# FIX.2 verification — re-run evidence (2026-12-13)

Stack relaunched on FIX.2 code (`run-backend.ps1` + apps 8143/8144/8145); `/actuator/health` UP; all apps HTTP 200. Evidence: `evidence/fix2/FIX2-verify.json` (driver `tools/qa/audit/fix2_verify.py`).

| Fix | Commit | Pinned tests | Live re-run |
|---|---|---|---|
| D-FF-02 second platform admin + approval | `2c949c2c` | `PlatformAdminApprovalTest` (create/duplicate 409/weak 422/forbidden 403/sign-in, A self-approve 409, B approve 200 PUBLISHED, last-admin 409); Flutter `platform_admins_test` + profile row visibility | V-ADMIN-01…06, V-TPL-01…07 PASS (201 create + DB flag + `PLATFORM_ADMIN_CREATED` audit, no password echoed; seeded `platform.b` present; template maker→checker end-to-end with DB asserts; cleanup restores seeded admins and deletes live rows) |
| A-FF-02/A-FF-01 OpenAPI error contract + `/r/*` | `0873c487` | `OpenApiContractTest` (4 tests: every `/api` op has 400/401/403/404/409/422/500 + ProblemDetail ref; schema props; `/r`+`/report` paths/tags/404/503; domain codes) | V-OPENAPI-01…04 PASS over **255 API operations, 0 missing**; spec = 230 paths (216 API + 12 public + new admin ops); ProblemDetail props include `code`/`messageKey`/`traceId` |
| GAP-U3 error/retry surfaces | `4c991155` (+ golden regen) | New: add-language catalog failure→`PtError`→Retry reloads; translation failed-jobs failure→`PtError`→Retry reloads. Pre-existing: Workshops throw→error card→Retry (`workshops_test`) | Widget-level proof (deterministic provider-throws); live stack serves the new builds (apps 200). Sweep: all 27 platform `.when` sites + `isLoading`/FutureBuilder/maybeWhen reviewed — main screens already rendered retryable `PtError`; fixed the 2 non-retry branches and normalized 6 raw `error.toString()` messages to the localized mapped message |
| pycache untracked + CI credential | `9c085ffe` | `git grep` old service literals = 0; `git ls-files '*.pyc'` = 0; ci.yml parses | CI run recorded in the FIX.2 handover (service passwords generated per run from `github.run_id`/`run_attempt`) |

Notes / deliberate deviations:

- **`/r/*` generic errors:** the public surface is `permitAll` HTML/binary, so 401/403 are provably impossible and bodies are not ProblemDetail JSON. It is excluded from the generic injection and documented explicitly instead (page: 200 / 404 unavailable / 503 generating — revoked or expired tokens answer **404**, this surface does not use 410; media/PDF: 200 or empty 404). Every `/api` operation still carries all seven error responses (contract-tested).
- **GAP-U3 scope:** technician/workshop apps untouched — their GAPS entries (U9/U10) do not mention skeleton-forever.
- **Goldens:** 9 platform goldens regenerated (profile shots for the new admins row; templates/document-types/config-health error shots for the mapped message) — committed separately after the four area commits.
- **Local Maven runs** require the environment exported from gitignored `server/.env.local` (`DB_PASSWORD`, `JWT_SECRET`, `APP_ENCRYPTION_KEY`, `DEV_SEED_PASSWORD`, …) plus `SPRING_PROFILES_ACTIVE=dev`; Python audit drivers additionally need `AUDIT_QA_PASSWORD` set to the seed password. Neither value is committed.

Full suites: `mvn -B test` **147 run / 0 failures** (4 skipped), flutter **447 + 281 + 359 all passed**, `npm run gate` PASS 0, platform bundle parity 8/8 PASS.
