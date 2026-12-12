Status: DRAFT, last updated 2026-12-10

# MODULE M0 — Phase 0: Stabilize & Secure (Steps 0.1–0.4)

## A. Current state (verified)

- Secrets as literals in tracked scripts: `run-backend.ps1:4-8`, `tools/qa/api_up.ps1:6-10`, `tools/qa/api_test_env.ps1:7-11` (`DB_PASSWORD`, `JWT_SECRET`, `APP_ENCRYPTION_KEY`, `DEV_SEED_PASSWORD`). Dev-tunnel URL tracked in `client/packages/auth/app.env:5-6`. Release guard `assertConfiguredForRelease()` at `client/packages/auth/lib/src/app_env.dart:79` has zero call sites.
- Webhook secret has known-placeholder default: `server/src/main/resources/application.yml:136`, `delivery/DeliveryWebhookService.java:36`. Compose never forwards it (`deploy/docker-compose.yml:66-81`).
- `/actuator/prometheus` is `permitAll` (`shared/security/SecurityConfig.java:91`).
- `ADMIN_TOTP_REQUIRED:false` default (`application.yml:98`, read `identity/AuthService.java:68`); no prod override in `application-prod.yml`.
- Technician release allows cleartext (`client/apps/technician_app/android/app/src/main/AndroidManifest.xml:8`).
- No forgot-password endpoint: rules permit `/api/v1/auth/password/**` (`SecurityConfig.java:90`) but `identity/api/AuthController.java:29-95` has no such route. Only admin-set resets exist (`identity/api/StaffController.java:80`, `PlatformHierarchyController.java:73`).
- No auth rate limiting (only delivery `DeliveryService.java:161-162`, public-report filter `reports/PublicReportRateLimitFilter.java:23-25`). Per-account lockout exists (`identity/User.java:152-153`).
- Workshop timezone bug: field exists (`tenancy/Workshop.java:30-31`), no setter (`:74-90` verified), create ignores it (`localization/PlatformWorkshopService.java:57-68`), update sets `changed=true` without persisting (`:99-103`).
- CI: Java tests skipped (`.github/workflows/ci.yml:49`, `server/Dockerfile:7`); Flutter tests only for technician (`ci.yml:34-35`); server integration tests hardcode `jdbc:mysql://localhost:3306` (`identity/LoginLockoutTest.java:28-29`); no Testcontainers/H2 dep (`server/pom.xml:146` only starter-test).
- Hybrid legacy/clean services wired (Task 3 table): `reports/ReportService.java`, `reports/PublicReportService.java`, `masterdata/MasterContentService.java`.
- Missing entirely: password-reset tokens/flow, auth rate limiter, hermetic test DB, coverage reporting.

## B. Gap list

| Kind | Items |
|---|---|
| Missing | Forgot-password flow + token table; auth IP rate limiting; Testcontainers; JaCoCo coverage; prod TOTP enforcement config |
| Partial | Webhook-secret fail-fast; prometheus protection; cleartext policy; timezone persistence; CI test coverage (1 of 3 apps) |
| Needs refactor | 3 secret-bearing scripts → env-only; `app.env` tracked tunnel → example + dart-define; `Workshop.setTimezone` missing; stale comment `PlatformWorkshopService.java:100-101` |
| Keep as is | Argon2 + lockout (`User.java:152-153`), refresh-token rotation, `ProductionSafetyGuard` pattern (:37-65, extend it), PII crypto, JWT ≥32-byte check (`SecurityConfig.java:39-40`) |

## C. Target design

M0 makes the current system safe to sell *from*, without model changes: (1) no secret can exist in git again and existing ones are dead; (2) prod config fails closed on placeholder/unsafe values via the existing guard pattern; (3) self-service password reset + IP throttling close the account-takeover surface; (4) every test suite runs hermetically in CI so later modules can be pinned by tests; (5) legacy freeze is documented and pinned, deletions gated on Task-3 evidence (with no-prod-data decision, data checks become row-count verifications). No org/billing/branding work in M0.

## D. Data model

Only **one** new table (all other M0 work is config/code):

**`password_reset_tokens`** — Flyway **V159** (`password_reset_tokens.sql`, confirm V159 free at implementation start; sequence must follow current max in `db/migration/`):

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | BINARY(16) PK | no | UuidV7, matches `users.id` pattern (`V1__core_tenancy_auth.sql:17`) |
| `user_id` | BINARY(16) FK → `users.id` | no | Index |
| `token_hash` | BINARY(32) UNIQUE | no | SHA-256 of random token (mirror `refresh_tokens.token_hash`, `V1:57`) |
| `expires_at` | DATETIME(6) | no | Issue +30 min |
| `consumed_at` | DATETIME(6) | yes | Single-use stamp |
| `created_at` | DATETIME(6) | no | |
| `ip_hash` | BINARY(32) | yes | Mirror `refresh_tokens.ip_hash` (`V1:62`) |

Migration order: **expand** (create table) → no backfill → **enforce** n/a (additive). Rollback: revert code, leave table (forward-only Flyway; dropping is a later explicit migration if ever needed). Retention: rows older than 7 days are dead weight — purge via existing retention-scheduler pattern in M6, not M0.

Config (not schema): `application-prod.yml` gains `truereport.auth.admin-totp.required: true`; Compose forwards `DELIVERY_WEBHOOK_SECRET`, `ADMIN_TOTP_REQUIRED`, `APP_PII_KEYS`, `APP_PII_ACTIVE_KEY_ID`, `SMTP_*`, `RETENTION_*`, `EVIDENCE_ALLOW_FILE_SOURCE` (names only; full list from `application.yml`).

## E. Backend design

| Class/file | Change |
|---|---|
| `run-backend.ps1`, `tools/qa/api_up.ps1`, `tools/qa/api_test_env.ps1` | Literal assignments (lines in §A) → env-read with throw-if-unset. Dev-only convenience preserved via local env, never literals |
| `delivery/DeliveryWebhookService.java:36` | Constructor `@Value` default removed → `${...}` no-default. Signature: `handle(provider, payload, signature)` unchanged (`:48`) |
| `shared/config/ProductionSafetyGuard.java` | Add `require(...)` checks (:96-98 pattern): webhook secret non-blank/non-placeholder; `admin-totp.required == true` in prod; prometheus not public (config-level) |
| `shared/security/SecurityConfig.java:91` | Remove `/actuator/prometheus` from permitAll matcher; keep `/actuator/health/**` public. MVP: `hasRole(PLATFORM_ADMIN)` (private management port = M6) |
| `identity/PasswordResetService.java` (new) | `request(email, ipHash) -> void` (always neutral; creates token row, mails link via existing SMTP mail sender); `reset(token, newPassword) -> void` (tx: hash lookup → expiry/consumed checks → `PasswordPolicy` → set hash → stamp consumed → revoke other sessions, mirroring `AuthService.changePassword:209`); `purgeExpired()` for scheduler reuse later |
| `identity/api/AuthController.java` | Add `POST /password/request`, `POST /password/reset` under existing permitAll (`SecurityConfig.java:90`); DTOs `PasswordResetRequest{email}`, `PasswordResetSubmit{token,newPassword}` with `@Valid` |
| `shared/security/AuthRateLimitFilter.java` (new) | Mirrors `PublicReportRateLimitFilter` (:23-25 in-memory map). Scope: `/api/v1/auth/login`, `/refresh`, `/2fa/**`, `/password/**`. Key: IP+path. Breach → 429 problem+json |
| `tenancy/Workshop.java` | Add `setTimezone(String)` after `:86` (mirror other setters `:74-90`) |
| `localization/PlatformWorkshopService.java` | create (`:57-68`): apply validated `request.timezone()`; update (`:99-103`): call setter, delete stale comment `:100-101`; invalid zone → validation problem (400) |
| `tenancy/api/WorkshopDto.java:5` | Add `timezone` field (additive JSON) |

Idempotency: password reset consume is single-transaction compare-and-stamp; double-submit → second call sees `consumed_at` set → 400 `PASSWORD_RESET_TOKEN_USED`. Errors: unknown/expired token → uniform 400 `PASSWORD_RESET_TOKEN_INVALID` (no oracle).

## F. API contract

| Endpoint | Auth | Request → Response | Errors |
|---|---|---|---|
| `POST /api/v1/auth/password/request` (new) | Public (rate-limited) | `{email}` → 202 neutral `{}` always | 429 `RATE_LIMITED` only |
| `POST /api/v1/auth/password/reset` (new) | Public (token) | `{token, newPassword}` → 200 `{}` | 400 `PASSWORD_RESET_TOKEN_INVALID|USED`, 400 policy (`PasswordPolicy.java:25-46` rules: 12–128, upper+lower+digit+special) |
| `GET /actuator/prometheus` | `PLATFORM_ADMIN` | metrics | 401/403 unauthenticated |
| `GET /api/v1/workshops/{id}` + platform workshop DTOs | unchanged roles | **Additive:** `timezone` field added to workshop DTO (`WorkshopDto.java:5`) | — |
| All other `/api/v1/**` | unchanged | unchanged | Rate-limit 429 may now appear on auth paths (documented compat note for mobile: show “too many attempts”, back off) |

Backward-compat: no field removed/renamed; shipped clients ignore new DTO field and new 429 on auth screens (they must handle it — M0 client cards).

## G. Business rules (testable)

1. Reset token: random ≥32 bytes, stored only as SHA-256 hash, expires 30 min, single-use.
2. Request endpoint response is identical for existing/non-existing/disabled emails (timing-neutral as feasible).
3. Successful reset revokes all *other* sessions (current session pattern per `AuthService.java:209`); user must log in with new password.
4. New reset request for same user invalidates prior unconsumed tokens (max 1 live token/user).
5. Auth rate limit: >30 login attempts/IP/10min (tunable const) → 429 until window passes; lockout (`User.java:152-153`) still applies per account independently.
6. Webhook secret: prod boot fails if unset or equal to the old placeholder.
7. TOTP required in prod: unenrolled admin is forced to enrol at login (exact challenge behaviour verified by test M0-L4); recovery codes remain valid.
8. Workshop timezone: must be valid IANA zone; create applies it; update persists it; omitted = keep existing (update) / entity default `Asia/Dubai` (create, `Workshop.java:31`).
9. Old JWT secret becomes invalid at rotation cutover; refresh-token sessions survive (opaque, DB-hashed).
10. `APP_ENCRYPTION_KEY` is **not** rotated in M0 unless re-encrypt job (Task 2 §0.1 R4) is executed first — with no-prod-data decision, re-encrypt applies to seed data only.

## H. Background jobs / events / webhooks

- No new schedulers. Password-reset mail is synchronous via existing SMTP (`spring-boot-starter-mail`, config `application.yml:13-23`).
- Audit events emitted (existing `FieldAuditService`/`AuditService` patterns): `PASSWORD_RESET_REQUESTED` (no email in payload — user_id only when found), `PASSWORD_RESET_COMPLETED`, `PASSWORD_RESET_FAILED`, `AUTH_RATE_LIMITED` (IP hash only, never raw IP in logs beyond existing patterns — **UNCLEAR** current IP-logging convention, follow it).

## I. Client work per app

Shared (`packages/auth`): wire `assertConfiguredForRelease()` after `AppEnv.load()` in each `main()`; add `forgotPassword(email)` + `resetPassword(token,pw)` to `AuthRepository`/`api_endpoints.dart`; handle 429 with localized “too many attempts” message (i18n key below).

| App | Work |
|---|---|
| Technician | Remove cleartext (`AndroidManifest.xml:8`) + release network-security config; sign-in screen gains “Forgot password?” → neutral confirmation state; **no in-app reset form at MVP** — email links to API-served web reset page (`PUBLIC_BASE_URL`, Thymeleaf, same pattern as public report pages). Offline/Drift sync: unaffected except token-refresh already handles JWT rotation. Golden tests for sign-in states (existing `test/` infra) |
| Workshop admin | Same forgot flow (web reset page fine). Settings timezone display: show workshop `timezone` from DTO once available (read-only OK in M0). No offline impact |
| Platform admin | Same forgot flow. Workshop form timezone field becomes functional (create+edit) with zone list from `intl` (no new dep). Transition-editor flag: wire `platform_features.dart:5` to `String.fromEnvironment('TRUEREPORT_WORKFLOW_EDITING')` per §0.4 |

Backend i18n keys needed (add to each client catalog under `server/src/main/resources/i18n/{platform_admin,workshop_admin,technician}/` + `common/` as applicable; exact existing key style to follow neighbouring `auth.*` keys): `auth.forgotPassword`, `auth.forgotPasswordSent`, `auth.resetPasswordTitle`, `auth.resetIssued`/`auth.tokenInvalid`, `auth.tooManyAttempts`. Languages: en first, ar/es/fr/de via existing translation desk (LibreTranslate workflow) — do not hand-write translations.

## J. Security & tenancy

Authz for new/changed surface:

| Action | Public | TECHNICIAN | WORKSHOP_ADMIN | PLATFORM_ADMIN |
|---|---|---|---|---|
| password/request, /reset | ✓ (rate-limited/token) | — | — | — |
| `/actuator/prometheus` | ✗ | ✗ | ✗ | ✓ |
| workshop timezone write | ✗ | ✗ | ✗ (platform-only today) | ✓ |

Isolation: reset tokens are per-user (global identity, `users` row); token hash lookup is the only credential — never keyed by workshop (pre-login state). Audit events carry `user_id` only. Rate-limit keys are IP-based for public endpoints (no tenant dimension pre-auth — correct).

## K. Observability

- Counters: `truereport.auth.password_reset{outcome}`, `truereport.auth.rate_limited{path}` (`MeterRegistry`, same style as `DeliveryWebhookService.java:50`).
- Boot log (guard): one line listing which prod checks passed (names only, never values).
- Alert (M0 minimal, manual): failed prod boot in deploy logs = page-worthy; formal alerting lands in M6.

## L. Tests

1. **Guard:** prod profile + placeholder webhook secret → startup failure; prod + `admin-totp.required=false` → failure (extend existing guard tests — **UNCLEAR** existing guard test file name; locate under `shared/config` tests at implementation).
2. **Security:** unauthenticated `/actuator/prometheus` → 401/403; platform admin → 200.
3. **Password reset integration:** request→token mail (fake SMTP capture as in existing tests)→reset→login new pw OK, old sessions 401, token reuse/expired → 400, unknown email → 202 identical body.
4. **Rate limit:** 31st login burst from one IP → 429; other IP unaffected; window expiry restores.
5. **Timezone:** create workshop with `Europe/Berlin` → DTO returns it; update changes it; invalid zone → 400; omitted fields preserved.
6. **CI/hermetic:** `mvn -B verify` green with Testcontainers MySQL (no localhost); `MigrationIntegrityTest` runs in CI covering `db/migration` + `db/migration-mysql` (fix locations at `:54`).
7. **Client:** goldens for forgot-Password states in all 3 apps; `app_env` unit test: release assert throws on localhost base URL.
8. **Secret hygiene:** repo-gate/gitleaks check in CI fails if literal pattern appears in the 3 scripts (pattern on variable name + quote, never value).

## M. Rollout

- Flags/config (names only): `ADMIN_TOTP_REQUIRED`, `DELIVERY_WEBHOOK_SECRET`, `JWT_SECRET`, `APP_ENCRYPTION_KEY`, `APP_PII_KEYS`, `APP_PII_ACTIVE_KEY_ID`, `DB_PASSWORD`, `DEV_SEED_PASSWORD`, `EVIDENCE_ALLOW_FILE_SOURCE` (unchanged in M0 pending product call — recording accepted-risk default `true`).
- Order: (1) rotate secrets R1–R6 (Task 2 runbook; no-prod-data simplifies R4) → purge history → (2) ship M0 code behind normal deploy (no flag needed; config changes are the flag) → (3) flip prod TOTP after admin enrolment comms → (4) CI hermetic switch (can land earlier in parallel).
- Rollback: code `git revert` per card; config revert env values; V159 table left in place (additive). History purge rollback = R0 bundle only.
- Env examples completed in same change set as Compose forwarding (`deploy/.env.example`, `api.env.example`).

## N. Acceptance criteria

☐ No literal secrets in tracked files (grep pattern clean) + full-history gitleaks clean ☐ Prod boot fails on placeholder webhook secret / TOTP-off ☐ Prometheus requires platform admin ☐ Forgot-password E2E (request→reset→login, sessions revoked) ☐ Auth burst → 429 in test ☐ Timezone create/update round-trip via API + DTO field present ☐ Release builds crash on localhost API base (guard) and technician release has no cleartext ☐ CI: `mvn -B verify` + all 3 Flutter suites green, zero `localhost:3306` in tests ☐ Legacy freeze markers + feature-flag honesty done; zero legacy deletions ☐ Coverage artifact published

## O. Agent task cards (each ≈1 dev-day, 1 session)

| ID | Title | Goal | Read first | Create/change | Exact steps |
|---|---|---|---|---|---|
| M0-01 | Env-only scripts | Kill tracked literals | `run-backend.ps1`, `tools/qa/api_up.ps1`, `tools/qa/api_test_env.ps1`, `.gitignore:2-9` | those 3 scripts | Replace literal assignments (§A lines) with env-read-or-throw; boot dev stack once to prove |
| M0-02 | Secret rotation + purge | Old secrets dead | Task 2 §0.1 runbook, `application.yml:90-98,119-136` | env/vault only, then history rewrite | Execute R0–R6 order; filter-repo purge; force-push; team re-clone notice; gitleaks verify |
| M0-03 | Fail-fast prod config | Placeholders can't boot prod | `ProductionSafetyGuard.java:34-98`, `deploy/docker-compose.yml:66-81`, both `.env.example` | guard, `application.yml`, compose, examples | Remove webhook default; add guard requires; forward+document all missing env names |
| M0-04 | Protect prometheus | Kill B3 | `SecurityConfig.java:84-101`, `application.yml:52-61` | `SecurityConfig.java` | Move matcher per §E; keep health public; add test L2 |
| M0-05 | Timezone fix | Persist zone end-to-end | `tenancy/Workshop.java`, `localization/PlatformWorkshopService.java:50-114`, `WorkshopDto.java` | entity, service, DTO, prod admin form | Setter + create/update apply + `ZoneId` validation + DTO field (§E) |
| M0-06 | Forgot-password backend | Self-service reset | `AuthController.java`, `AuthService.java:209,365-375`, `PasswordPolicy.java`, `V1` refresh-token pattern | V159 migration, `PasswordResetService`, DTOs, controller, mail template | Implement §D–§G rules 1–4; neutral responses; session revoke |
| M0-07 | Auth rate limiting | Per-IP throttle | `PublicReportRateLimitFilter.java`, `DeliveryService.java:161-162` | new filter + `SecurityConfig` wiring | §E filter; 429 problem shape matches existing errors |
| M0-08 | Client forgot + release guard | Screens + fail-loud releases | `packages/auth/lib/src/app_env.dart`, each app `main.dart`, sign-in screens | auth package, 3 apps, technician manifest | Wire assert; forgot entry + states; i18n keys en; cleartext removal + release config; goldens |
| M0-09 | Hermetic CI | Tests actually run | `.github/workflows/ci.yml`, `server/pom.xml:146`, `LoginLockoutTest.java:28-29`, `MigrationIntegrityTest.java:12,54` | pom (Testcontainers+JaCoCo), test bases, ci.yml, `server/Dockerfile` comment | Container DB; strip localhost URLs; ungate migration test both locations; all-app flutter test steps; coverage artifact |
| M0-10 | Legacy freeze + flag honesty | Pin, don't delete | Task 3 table, `jobs/api/WorkshopJobController.java:23`, `platform_features.dart:5`, `FEATURE_FLAGS.md:9-29`, `docs/invariants.md:29-34` | controller Javadoc, `Invitation.java` Javadoc, feature provider, docs | Deprecation notes; wire dart-define flag; correct kill-list doc; refresh `repo_map.md:2` stamp |

Dependencies: M0-02 after M0-01 (scripts must read env before new secrets are issued); M0-03 with M0-02 (secret names finalized); M0-08 after M0-06/M0-07; M0-09 independent, land early in parallel; M0-10 anytime.

---

## CORRECTIONS FROM LOGIC SPEC (appended 2026-12-10)

Added after the full logic-spec + verification pass (`logic-spec-*.md`,
`verification-pass.md`, `issue-register.md` W-G1/P-G2/T-G3/T-G8/T-G9/E-03/E-04).
These corrections supersede the sections above where they conflict.

1. **M0-08 scope grows (blocker W-G1/P-G2):** TOTP *enrolment + recovery-code UI*
   (platform profile AND workshop settings) and a *workshop login verify step*
   (`verifyTwoFactor` — currently zero calls in workshop lib,
   `workshop_login_page.dart:59-60` maps challenge → error) must ship **BEFORE**
   the `ADMIN_TOTP_REQUIRED` prod flip. New acceptance test: unenrolled
   workshop admin enrols and logs in with TOTP; recovery code also works.
   Platform already has the verify surface (`platform_login_page.dart:54-65`);
   enrolment UI exists **nowhere** in any client (grep-verified).
2. **Rule G7 is wrong and must be rewritten:** there is no “forced to enrol at
   login” flow in any client. Correct rule: *enrolment is a profile action;
   verify is a login action* — both are new M0-08 work (item 1). Until they
   ship, flipping the flag locks out every unenrolled admin.
3. **Technician TOTP stays unsupported:** technician login maps `AuthChallenge`
   → `unsupportedStep` error (`technician_sign_in_page.dart:15,60-61`) by
   product decision; M0 must not add technician TOTP UI. Server-side technician
   enrolment remains forbidden — technicians authenticate password-only.
4. **M0-07 rate limiter must not trust the first `X-Forwarded-For`** unless
   behind a known proxy (finding E-03): the existing public-report filter
   trusts it (`PublicReportRateLimitFilter.java:58`, fallback `:62`), which is
   spoofable when the API port is directly reachable (current Compose shape).
   M0-07 keys on `getRemoteAddr()` by default; XFF honouring is opt-in config
   naming the trusted proxy hop count.
5. **Add guard tests — none exist:** no `ProductionSafetyGuard` test in
   `server/src/test` (grep-verified; shared tests are only Retention/PiiSearch/
   InstantTimes/PageValidator). M0-03 gains tests: prod boot fails on
   placeholder webhook secret and on `admin-totp.required=false`.
6. **Add iOS Info.plist verification card (new M0-08 sub-card):** technician
   `ios/Runner/Info.plist` has no camera/photo/mic usage strings (grep-verified
   empty). Either add `NSCameraUsageDescription` /
   `NSPhotoLibraryUsageDescription` (and mic if video audio is captured —
   **UNCLEAR**, decide from capture service) or prove plugin injection with a
   device build; record outcome. Blocks any iOS store submission.
7. **Reconnect-sync tests (T-G3 resolved):** technician sync is **not**
   manual-only — connectivity listeners auto-flush at
   `bay_home_page.dart:160-169` (full syncAll + invalidations) and
   `assessment_screen.dart:1178-1182` (evidence flush). M0/M1 test plans must
   cover offline→online auto-sync; a branch switch in M1 must account for
   listeners firing mid-switch.
8. **Replay order is defined (T-G9 resolved):** `ORDER BY created_at ASC`
   (`offline_store.dart:545`). Dependent-op ordering (evidence before
   assessment referencing it) is by creation time only — tests may assert
   deterministic replay; do not treat order as unspecified.

Sequencing change implied by (1)+(2): **M0-08 (enrol+verify UI) moves before
the M0-03 TOTP flip**, and M0-02 rotation order R4 (encryption key) remains
gated on the Q04/Q05 answers in `open-questions.md`.

---

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol UI, no
verify UI work, no recovery-code UI. Existing server TOTP code stays dormant
(flag off); removal is optional later cleanup.

Compensating controls KEPT: password policy, lockout, M0-07 auth rate limiter
(with the XFF fix), forgot-password flow.

Superseded in THIS file:
- Issues W-G1 and P-G2 = **SUPERSEDED (moot)**.
- Rule G7 ("forced to enrol at login") and the M0-08 expanded TOTP scope
  (enrolment UI in platform profile + workshop settings, workshop login
  verify surface) = **REMOVED**. The `ADMIN_TOTP_REQUIRED` flip in M0-03/§0.2
  = **REMOVED**. `ProductionSafetyGuard` must NOT require TOTP; the TOTP
  guard test is dropped.
- KEPT from the corrections above: guard tests for placeholder secrets,
  XFF fix in M0-07, iOS Info.plist card, reconnect-sync tests, replay-order
  note (item 5/7/8 of previous appendix stand; items 1–3 are void).
- M0-08 reverts to its original scope minus all TOTP work.

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10) — M0 impact: NONE on scope

No M0 card touches job creation; M0-09 hermetic CI will later also run the
JC-series tests (JC-01..JC-08 live in M1/M2/M3 per
`technician-job-creation.md`). Recorded here only so the freeze in M0-10 is
understood to cover the *new* technician endpoint surface when it lands in M1
(freeze = no deletions until traffic/hybrid gates, as before).
- New open item: re-evaluate 2FA for PLATFORM_ADMIN before enterprise/SSO
  sales (SSO in Phase 5 will cover most customers) — `open-questions.md`.
