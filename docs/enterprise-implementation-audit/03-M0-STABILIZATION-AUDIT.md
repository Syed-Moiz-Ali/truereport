# 03 - M0 Stabilization & Security Audit

Audited at HEAD `5f914e2` (branch `feat/o0-01-options-audit`), `main` `d844a814`.
Plan source: `docs/enterprise-plan/M0-stabilize-secure.md` + decision appendices
(NO-2FA, technician creation) + `00-decisions.md`.

Runtime evidence at this revision: `npm run gate` PASS, `flutter analyze --fatal-infos`
clean, Flutter suites ×3 green, `mvn -B verify` recorded in
`22-TEST-EVIDENCE-REGISTER.md`.

## Card-by-card

### M0-01 - Env-only scripts

- Requirement: no secret literals in tracked scripts; launchers read env and fail loudly.
- Expected: `run-backend.ps1`, `tools/qa/api_up.ps1`, `tools/qa/api_test_env.ps1` contain no secret values.
- Actual: all three parse the gitignored `server/.env.local`, throw when absent, and require
  `DB_PASSWORD`/`JWT_SECRET`/`APP_ENCRYPTION_KEY` (+`DEV_SEED_PASSWORD` in run-backend) to be non-empty.
  The only literals left are non-secret environment settings (DB URL/user name, ports, profile).
- Evidence: `run-backend.ps1:11-35`, `tools/qa/api_up.ps1:4-19`, `tools/qa/api_test_env.ps1:4-17`.
- Classification: **VERIFIED_COMPLETE** (static).

### M0-02 - Secret rotation + history purge

- Requirement: rotate compromised secrets and purge history.
- Actual: rotation is recorded as done (`1956a20d`) and the current tree carries no secret values
  (M0-01). The history purge is explicitly deferred by founder decision (2026-12-15)
  until the repo is public/shared. This audit cannot confirm the old values are dead
  (they are outside the repo).
- Evidence: `docs/enterprise-plan/00-decisions.md` "HISTORY PURGE DEFERRED"; GO-LIVE-GATE S1 pending.
- Classification: **DEFERRED_BY_APPROVED_DECISION** (purge); rotation **IMPLEMENTED_BUT_RUNTIME_UNVERIFIED**.

### M0-03 - Fail-fast prod config

- Requirement: prod boot fails on placeholder webhook secret.
- Actual: `ProductionSafetyGuard.require(...)` rejects blank/placeholder `DELIVERY_WEBHOOK_SECRET`
  (`ProductionSafetyGuard.java:55`); `DeliveryWebhookService` has no default (`:36`);
  `application.yml:312` is `${DELIVERY_WEBHOOK_SECRET:}`; Compose uses `${DELIVERY_WEBHOOK_SECRET:?…}`
  (`deploy/docker-compose.yml:86`).
- Tests at HEAD: `ProductionSafetyGuardTest` 10/10, `SecretPlaceholderConfigTest` 2/2.
- Classification: **VERIFIED_COMPLETE** (static + backend suite).

### M0-04 - Protect Prometheus

- Requirement: `/actuator/prometheus` platform-admin only; health public.
- Actual: matcher `hasAnyRole("PLATFORM_ADMIN","PLATFORM_OWNER")`
  (`SecurityConfig.java:125-126`); health is permitAll (`:118`). BILLING/SUPPORT_RO stay denied.
- Tests at HEAD: `ActuatorPrometheusSecurityTest` 1/1.
- Classification: **VERIFIED_COMPLETE** (static + backend suite).

### M0-05 - Timezone persistence

- Requirement: valid IANA zone persisted on create/update; DTO exposes it; invalid -> 400.
- Actual: `Workshop.setTimezone` (`Workshop.java:93-94`), validated before mutation in
  `PlatformWorkshopService`, DTO field present, catalog endpoint exists.
- Tests at HEAD: `WorkshopTimezoneIntegrationTest` 3/3.
- Gap: the workshop-admin read-only display (§I) was deferred (no workshop-detail fetch in that app).
- Classification: **PARTIALLY_IMPLEMENTED** (backend complete; one §I client display deferred).

### M0-06 - Forgot password backend

- Requirement: request/reset endpoints, hashed single-use token, expiry, session revoke, neutral responses.
- Actual: `POST /auth/password/request` and `/reset` (`AuthController.java:52-65`),
  `PasswordResetService`, `V160__password_reset_tokens.sql`, SHA-256 hash only, all sessions revoked.
- Tests at HEAD: `PasswordResetIntegrationTest` 5/5, `PasswordResetPageTest` 2/2.
- Classification: **VERIFIED_COMPLETE** (static + backend suite).

### M0-07 - Auth rate limiting (XFF fix)

- Requirement: per-IP throttle on auth paths; XFF not trusted by default.
- Actual: `AuthRateLimitFilter` + shared `ClientIpResolver` (remoteAddr default, XFF only at
  configured trusted hops); budgets `application.yml` (30 login / 5 request / 10 reset / 60 refresh / 10 2fa per PT10M).
- Tests at HEAD: `AuthRateLimitFilterTest` 10/10, `ClientIpResolverTest` 3/3, `AuthRateLimitIntegrationTest` 1/1.
- Classification: **VERIFIED_COMPLETE** (static + backend suite).

### M0-08 - Client forgot + release guard + iOS plist

- Requirement: forgot flow in all 3 apps, release guard wired, cleartext removed, iOS usage strings.
- Actual: `AppEnv.assertConfiguredForRelease()` called in all three mains
  (`platform_admin_app/lib/main.dart:31`, `workshop_admin_app/lib/main.dart:25`, `technician_app/lib/main.dart:23`);
  Android uses a network-security config (no `usesCleartextTraffic`); iOS `Info.plist` has
  `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`.
- Tests: `app_env_test` (auth package), forgot-flow widget tests; all three app suites green.
- Classification: **VERIFIED_COMPLETE**.

### M0-09 - Hermetic CI

- Requirement: Testcontainers MySQL, `mvn verify`, all-app Flutter tests, migration integrity, coverage.
- Actual: Testcontainers BOM pinned in `server/pom.xml`, `support/HermeticMysql` listener,
  `MigrationIntegrityTest`, JaCoCo check; `.github/workflows/ci.yml` runs `npm run gate`,
  all three Flutter suites with coverage, l10n tests, golden reproducibility and `mvn -B verify`.
- Note: two later commits on `feat/m0-09-hermetic-ci` are not in main: `59efc4e3` (languages page)
  is obsolete because the Languages module was removed in L5-01; `0574ab88` (report PDF readiness)
  is structurally superseded by the M2-03B/R3-01 report split, but its core guard
  (`pdfReady` only when the PDF is renderable) is still absent on main - recorded as a low finding (REP-01).
- Classification: **VERIFIED_COMPLETE** for the card; unmerged-fix note recorded separately.

### M0-10 - Legacy freeze + flag honesty

- Status: CLOSED/SUPERSEDED by founder decision 2026-12-15 (legacy screens deleted by the 2026-12 UI rebuild).
- Classification: **SUPERSEDED**.

## M0 summary

| Classification | Cards |
|---|---|
| VERIFIED_COMPLETE | M0-01, M0-03, M0-04, M0-06, M0-07, M0-08, M0-09 |
| PARTIALLY_IMPLEMENTED | M0-05 (workshop-admin timezone display) |
| IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | M0-02 (rotation) |
| DEFERRED_BY_APPROVED_DECISION | M0-02 (purge) |
| SUPERSEDED | M0-10 |
