# Security facts with repository evidence (M6-11)

Companion to [`PEN-TEST-READINESS.md`](PEN-TEST-READINESS.md). Every claim that can be evidenced from the repository is listed here with its `file:line`, a re-check command, and a status: **PROVEN** (code and, where noted, a test/doc), **PARTIAL** (control exists but does not cover the whole claim), **UNPROVEN** (cannot be validated from the repo). Do not treat an UNPROVEN row as a control.

Conventions: paths are repo-relative; commands run from the repo root. `:NN` is a line at pack time.

## AuthN and sessions

| ID | Claim | Evidence | Re-check | Status |
|---|---|---|---|---|
| F-01 | JWT is HS256 with an env-only secret of at least 32 bytes | `server/src/main/java/com/truereport/shared/security/SecurityConfig.java:38-44` | `rg -n "32 bytes" server/src/main/java/com/truereport/shared/security/SecurityConfig.java` | PROVEN |
| F-02 | The JWT issuer is validated | `SecurityConfig.java:52-57` | `rg -n "createDefaultWithIssuer" server/src/main/java` | PROVEN |
| F-03 | Access token default TTL is 15 minutes; refresh 30 days | `server/src/main/resources/application.yml:135-136` | `rg -n "access-ttl|refresh-ttl" server/src/main/resources/application.yml` | PROVEN |
| F-04 | Dev profile raises the access TTL - do not measure TTL on a dev box | `server/src/main/resources/application-dev.yml:9-10` | `rg -n "access-ttl" server/src/main/resources/application-dev.yml` | PROVEN |
| F-05 | Refresh-token reuse revokes the whole family | `server/src/main/java/com/truereport/identity/AuthService.java:194-206`, `RefreshTokenRevoker.java:15-43` | `rg -n "AUTH_REFRESH_REUSED" server/src/main/java` | PROVEN |
| F-06 | Every request re-checks user ACTIVE, session ACTIVE and stored selection | `CurrentUserService.java:84-139` | `rg -n "AUTH_SESSION_INACTIVE" server/src/main/java/com/truereport/shared/security/CurrentUserService.java` | PROVEN |
| F-07 | Passwords are hashed with Argon2 | `SecurityConfig.java:60-62` | `rg -n "Argon2PasswordEncoder" server/src/main/java` | PROVEN |
| F-08 | Password policy: 12-128 chars, upper/lower/digit/special | `server/src/main/java/com/truereport/identity/PasswordPolicy.java:9-11,25-46` | `rg -n "length\(\) < 12" server/src/main/java/com/truereport/identity/PasswordPolicy.java` | PROVEN |
| F-09 | 5 failed logins lock the account for 15 minutes | `User.java:177-191` | `rg -n "lockedUntil = now.plusMinutes\(15\)" server/src/main/java/com/truereport/identity/User.java` | PROVEN |
| F-10 | Clients keep the session in secure storage | `client/packages/auth/lib/src/session_store.dart:3-19` | `rg -n "FlutterSecureStorage" client/packages/auth/lib` | PROVEN |

## AuthZ and tenancy

| ID | Claim | Evidence | Re-check | Status |
|---|---|---|---|---|
| F-11 | Route matcher split: billing-first, support read-only, platform writes OWNER-only | `SecurityConfig.java:104-147` (split `:136-146`) | `rg -n "PLATFORM_BILLING|PLATFORM_SUPPORT_RO" server/src/main/java/com/truereport/shared/security/SecurityConfig.java` | PROVEN |
| F-12 | `/actuator/prometheus` requires `PLATFORM_ADMIN` or `PLATFORM_OWNER`; the edge 404s all non-health actuator paths | `SecurityConfig.java:125-126`; `deploy/proxy/Caddyfile:52-59` | `rg -n "actuator/prometheus" server/src/main/java deploy/proxy/Caddyfile` | PROVEN |
| F-13 | The claimed platform sub-role must equal the user's effective role | `CurrentUserService.java:141-151` | `rg -n "effectivePlatformRole" server/src/main/java/com/truereport/shared/security/CurrentUserService.java` | PROVEN |
| F-14 | Tenant scope is resolved server-side from the token + stored selection, never from a request id | `CurrentUserService.java:84-200` | `rg -n "getScope\(\)" server/src/main/java/com/truereport/shared/security/CurrentUserService.java` | PROVEN |
| F-15 | Branch access = active branch memberships union org coverage (AREA_MANAGER limited to assigned branches) | `CurrentUserService.java:222-273` | `rg -n "AREA_MANAGER" server/src/main/java/com/truereport/shared/security/CurrentUserService.java` | PROVEN |
| F-16 | Suspended organisations fail every scope; public links bypass this service | `CurrentUserService.java:33-46,339-343` | `rg -n "public links" server/src/main/java/com/truereport/shared/security/CurrentUserService.java` | PROVEN |
| F-17 | API-key principals get exactly one branch and no platform/org authority | `CurrentUserService.java:202-220` | `rg -n "requireApiKey" server/src/main/java` | PROVEN |
| F-18 | API keys are stored only as SHA-256, with a 12-char display prefix | `server/src/main/java/com/truereport/identity/ApiKeyService.java:41-43,159-168,212-222` | `rg -n "key_hash" server/src/main/java/com/truereport/identity/ApiKeyService.java` | PROVEN |
| F-19 | API-key requests are rate limited per key hash before the DB lookup (default 60/min) | `server/src/main/java/com/truereport/shared/security/ApiKeyRateLimiter.java:24,34-49`; `ApiKeyAuthenticationFilter.java:83-87` | `rg -n "api-key:" server/src/main/java` | PROVEN |
| F-20 | API-key authorities are `APIKEY_*` only (never `ROLE_*`) with a deny-by-default scope map | `ApiKeyAuthentication.java:32-46`; `ApiKeyAuthenticationFilter.java:121` | `rg -n "APIKEY_JOBS_READ" server/src/main/java` | PROVEN |

## Cryptography and sensitive data

| ID | Claim | Evidence | Re-check | Status |
|---|---|---|---|---|
| F-21 | PII is encrypted with AES-GCM (12-byte IV, 128-bit tag) in an envelope carrying the key id | `server/src/main/java/com/truereport/shared/security/PiiCrypto.java:21-22,84-101` | `rg -n "AES/GCM/NoPadding" server/src/main/java` | PROVEN |
| F-22 | Customer name/phone/email and VIN/plate columns use the PII converter | `server/src/main/java/com/truereport/jobs/InspectionJob.java:51-61,72-78`; `PiiStringConverter.java:7` | `rg -n "PiiStringConverter" server/src/main/java/com/truereport/jobs/InspectionJob.java` | PROVEN |
| F-23 | PII keys come from the environment (key ring or fallback), never code | `PiiCipher.java:12-30`; `PiiCrypto.java:53-81`; `server/.env.example:1-15` | `rg -n "APP_PII_KEYS|APP_ENCRYPTION_KEY" server/.env.example server/src/main/java/com/truereport/shared/security` | PROVEN |
| F-24 | Public report tokens are 32 SecureRandom bytes and only their SHA-256 is stored/looked up | `server/src/main/java/com/truereport/reports/ReportTokenService.java:14-30`; `PublicReportService.java:111` | `rg -n "findByTokenHash" server/src/main/java` | PROVEN |
| F-25 | Outbound webhooks are HMAC-SHA256 signed | `server/src/main/java/com/truereport/webhook/WebhookSigner.java:29-35` | `rg -n "HmacSHA256" server/src/main/java/com/truereport/webhook` | PROVEN |
| F-26 | Inbound delivery webhooks verify an HMAC in constant time | `server/src/main/java/com/truereport/delivery/DeliveryWebhookService.java:88-102` | `rg -n "MessageDigest.isEqual" server/src/main/java/com/truereport/delivery` | PROVEN |
| F-27 | SSO state is stored hashed, single-use (atomic UPDATE), with the nonce; 10-minute TTL | `SsoLoginState.java:17-20,31-38`; `SsoLoginStateRepository.java:14-21`; `SsoProperties.java:36` | `rg -n "state_hash|consume" server/src/main/java/com/truereport/identity/sso` | PROVEN |
| F-28 | ID tokens: asymmetric-alg allowlist, JWKS signature, exact issuer, audience, expiry, constant-time nonce | `IdTokenVerifier.java:29-37,42-45` | `rg -n "ALLOWED_ALGORITHMS" server/src/main/java/com/truereport/identity/sso/IdTokenVerifier.java` | PROVEN |
| F-29 | Org SSO client secrets are encrypted at rest and masked in DTOs | `PROGRESS.md` M5-01 row (`SecretCipher AES-GCM`, masked DTO) | `rg -n "client_secret_enc" server/src/main` | PROVEN |

## Config, limits and hardening

| ID | Claim | Evidence | Re-check | Status |
|---|---|---|---|---|
| F-30 | Secrets are env-only; the prod boot guard rejects blank/placeholder secrets | `application.yml:134`; `ProductionSafetyGuard.java:50-107`; `server/.env.example:1-15` | `rg -n "placeholder" server/src/main/java/com/truereport/shared/config/ProductionSafetyGuard.java` | PROVEN |
| F-31 | Error responses never include the message or stack trace | `application.yml:8-10` | `rg -n "include-stacktrace" server/src/main/resources/application.yml` | PROVEN |
| F-32 | CORS uses configured origin patterns and `allowCredentials=false` | `SecurityConfig.java:154-169` | `rg -n "setAllowCredentials" server/src/main/java/com/truereport/shared/security/SecurityConfig.java` | PROVEN |
| F-33 | Auth endpoints are limited per IP (10-min window: login 30, password request 5, reset 10, refresh 60, 2fa 10, sso 30) | `AuthRateLimitFilter.java:65-75` | `rg -n "login-max-attempts" server/src/main/java server/src/main/resources` | PROVEN |
| F-34 | Public report paths are limited to 240 requests/min per resolved client IP | `PublicReportRateLimitFilter.java:29-53` | `rg -n "private static final int LIMIT" server/src/main/java/com/truereport/reports/PublicReportRateLimitFilter.java` | PROVEN |
| F-35 | X-Forwarded-For is honoured only for the configured trusted proxy hops (never the first entry) | `ClientIpResolver.java:33-52` | `rg -n "trusted-proxy-hops" server/src/main` | PROVEN |
| F-36 | Other app limiters: job create 20/user/hour, delivery 10/hour, SMS/WhatsApp 20/recipient/hour, push 30/user/min | `application.yml:214,267,285,305,323` | `rg -n "rate-per" server/src/main/resources/application.yml` | PROVEN |
| F-37 | Edge terminates TLS, redirects HTTP with 308, sets HSTS/nosniff/frame-deny/referrer, caps the body at 60MB | `deploy/proxy/Caddyfile:21-50` | `rg -n "Strict-Transport-Security|max_size" deploy/proxy/Caddyfile` | PROVEN (config) |
| F-38 | Prod multipart caps: 50MB file, 55MB request | `server/src/main/resources/application-prod.yml:7-12` | `rg -n "max-file-size" server/src/main/resources/application-prod.yml` | PROVEN |
| F-39 | Backups are encrypted (AES-256-CBC, PBKDF2) with the key outside the repo; restore drill scripted | `deploy/backup/backup.env.example:16-23,40-42`; `deploy/backup/backup.sh`; `deploy/backup/restore-drill.sh`; `deploy/BACKUP-RESTORE.md` | `rg -n "BACKUP_ENCRYPTION_KEY" deploy/backup deploy/BACKUP-RESTORE.md` | PROVEN (mechanism) |
| F-40 | Staging is isolated (own project, DB, volumes, ports, mail capture) | `deploy/STAGING.md` §1 | `rg -n "truereport-staging" deploy/STAGING.md deploy/docker-compose.staging.yml` | PROVEN |
| F-41 | No WebView or deep-link handler exists in the clients | `grep` for webview/uni_links/app_links over `client/` returns no matches (2026-12-18) | `rg -ni "webview|uni_links|app_links" client` | PROVEN |
| F-42 | Audit is single-writer in `platform_audit_events` | `PROGRESS.md` M2-02 row | `rg -n "platform_audit_events" server/src/main/java/com/truereport/audit` | PROVEN |

## Not provable from the repository (UNPROVEN)

Do not assume these are in place - they need a live host, an external owner, or an absent tool:

- TLS rating (A) on the staging proxy - needs the live host (G-03).
- Dependency/image vulnerability scans - no scanner is configured in CI (G-01).
- Timed backup restore drill on the staging host (G-04).
- Playwright journeys against staging - no staging host (G-05).
- DPA template, subprocessor list, 72h breach runbook - founder/legal (G-06).
- Break-glass OWNER recovery drill - documentation only (G-07).
- Two-factor authentication - intentionally absent (R-2FA).
- Mobile binary hardening and store review - outside this pack.
- Backup encryption-key custody - founder/ops (Q90).
- Any statement about production configuration - production is out of scope.
