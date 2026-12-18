# M6-11 - Pen-test readiness pack

Status: **pack DONE 2026-12-18**, branch `feat/m6-11-pen-test-pack`.
The pen-test **engagement** is founder/external follow-up: this pack prepares it, it is not the test.

| Field | Value |
|---|---|
| Card | `M6-11` ([`PROGRESS.md`](../../enterprise-plan/PROGRESS.md)) |
| Spec | [`M6-scale-ops.md`](../../enterprise-plan/M6-scale-ops.md) §J checklist, §O M6-11 |
| Facts file | [`SECURITY-FACTS.md`](SECURITY-FACTS.md) |
| Input pack | [`audit-2026-12/EXECUTIVE.md`](../audit-2026-12/EXECUTIVE.md), [`audit2/EXECUTIVE.md`](../audit-2026-12/audit2/EXECUTIVE.md), [`fulltest/CERTIFICATE.md`](../fulltest/CERTIFICATE.md), [`L6-READINESS.md`](../loc-simplification/L6-READINESS.md) |
| Exit gate | [`GO-LIVE-GATE.md`](../../enterprise-plan/GO-LIVE-GATE.md) S4 (pen-test completed, criticals/highs fixed) |
| Owner | Founder / security lead; fixes by the owning module |

Conventions: code evidence is written as `repo/relative/path.ext:line` in inline code (line numbers at pack time); document evidence is a markdown link. [`SECURITY-FACTS.md`](SECURITY-FACTS.md) carries the re-check command for every claim, so a tester can validate instead of trusting this file.

## 1. Purpose

This pack gives an external pen-tester everything needed to start without discovery overhead: scope, environment, architecture, auth model, data classification, threat model, known findings, test tenants, rules of engagement and reporting expectations. It also gives the founder a single readiness view.

Non-goals: performing the test, fixing findings, or claiming certification. Anything that cannot be evidenced from the repository is marked **UNPROVEN** instead of asserted (§7.5).

## 2. Scope

### 2.1 In scope

| Area | Included |
|---|---|
| Clients | `platform_admin_app`, `workshop_admin_app`, `technician_app` (Flutter, web + mobile targets) |
| API | Spring Boot modular monolith (`server/`), `/api/v1/**`, `/r/**` public reports, actuator surface |
| Data | MySQL 8.4, filesystem object storage (evidence, exports, branding) |
| Edge | Caddy reverse proxy (TLS termination, security headers, body limit) |
| Flows | Sign-in/refresh/forgot-reset, SSO (OIDC), org/branch selection, job lifecycle, assessments, evidence upload, report publish, public report link, PDF, delivery (email/webhook), API keys, platform console, billing console reads, export/delete, rate limits, logging/PII |
| Environment | Staging only ([`STAGING.md`](../../../deploy/STAGING.md)), synthetic data |

### 2.2 Out of scope

- Production environment and production data - never targeted.
- Host OS, container runtime, hosting/network internals, physical access, social engineering, phishing.
- DDoS capacity/stress testing beyond rate-limit behaviour (load baseline: [`LOAD.md`](../fulltest/LOAD.md)).
- Third-party internals: LibreTranslate, SMTP provider, SMS/WhatsApp/push vendors, payment gateway (only the manual provider ships), external IdP. Test the integration surface, not the vendor.
- Mobile store binaries and OS-level hardening (source/config review is fair game).
- Dependency CVE sweep: **no scanner runs in CI yet** (§7.5 G-01) - manual scan findings are welcome, but readiness does not claim it.

### 2.3 Target environment

| Env | URL pattern | State |
|---|---|---|
| Staging | `https://staging.<domain>` and `*.staging.<domain>` | Compose overlay + runbook shipped ([`docker-compose.staging.yml`](../../../deploy/docker-compose.staging.yml), [`STAGING.md`](../../../deploy/STAGING.md)); host, DNS and certificate are ops action |
| Local | `http://127.0.0.1:8080` API; web apps on 8143/8144/8145 | Developer reference only |

Isolation: staging has its own Compose project, database, volumes, ports and mail capture; un-anonymised production data must never be restored there ([`STAGING.md`](../../../deploy/STAGING.md) §1 and §8).

## 3. Architecture overview

```
 Internet
    |
    v
 Caddy edge (TLS, HSTS, 60MB body cap, actuator 404)        deploy/proxy/Caddyfile
    |  private compose network
    v
 Spring Boot API ---> MySQL 8.4 (private)
    |            \---> filesystem object storage (evidence/exports/branding)
    |            \---> LibreTranslate (internal)
    +--> SMTP / SMS / WhatsApp / push / webhook / billing gateway (outbound, env-configured)
    +--> OIDC IdP (per-org SSO; browser redirect + back-channel token exchange)
 Clients: Flutter web apps behind the edge; Flutter mobile apps (technician) over HTTPS
 Observability: Prometheus -> Grafana / Alertmanager (opt-in profile, loopback-bound)
```

| Component | Where | Note |
|---|---|---|
| API | `server/` | Spring Boot, Java 25, stateless JWT |
| DB | MySQL 8.4 | Flyway forward-only migrations |
| Edge | `deploy/proxy/Caddyfile` | Certificate pasted from the host; no proxy-level rate limit |
| Observability | `deploy/observability/` | [`OBSERVABILITY.md`](../../../deploy/OBSERVABILITY.md) |
| Backups | `deploy/backup/` | [`BACKUP-RESTORE.md`](../../../deploy/BACKUP-RESTORE.md) |
| Image pipeline | `.github/workflows/image.yml`, `deploy/promote.*` | [`IMAGE-PIPELINE.md`](../../../deploy/IMAGE-PIPELINE.md) |

## 4. Authentication and authorisation model

### 4.1 Sessions and tokens

- Password login issues a short-lived access JWT (default 15 min, `application.yml:135`) and a 30-day rotating refresh token (`application.yml:136`). Refresh reuse revokes the whole token family (`AuthService.java:194-206`, `RefreshTokenRevoker.java:15-43`).
- The JWT is HS256 signed with an env-only secret of at least 32 bytes (`SecurityConfig.java:38-44`); the issuer is validated (`SecurityConfig.java:52-57`). Every request re-checks user ACTIVE, session ACTIVE and the stored selection (`CurrentUserService.java:84-139`).
- Passwords are Argon2 (`SecurityConfig.java:60-62`), 12-128 chars with upper/lower/digit/special (`PasswordPolicy.java:9-11,25-46`); 5 failures lock the account for 15 minutes (`User.java:177-191`).
- Clients keep the session in secure storage (`client/packages/auth/lib/src/session_store.dart:3-19`).

### 4.2 Scopes, roles, permissions

| Layer | Values | Where |
|---|---|---|
| Token scope | `PLATFORM`, `ORG`, `WORKSHOP` | `CurrentUserService.java:53,108-139` |
| Platform sub-roles | `PLATFORM_OWNER`, `PLATFORM_BILLING`, `PLATFORM_SUPPORT_RO` (legacy `PLATFORM_ADMIN` = OWNER grace) | `SecurityConfig.java:64-81`, `CurrentUserService.java:141-151` |
| Org roles | `ORG_OWNER`, `ORG_ADMIN`, `AREA_MANAGER` | `CurrentUserService.java:157-185,345-350` |
| Branch roles | `WORKSHOP_ADMIN`, `TECHNICIAN` | `CurrentUserService.java:187-196,352-356` |
| Org permissions | `BRANCH_OPERATE`, `ORG_USERS`, `ORG_TEMPLATES`, `ORG_REPORTS`, `BILLING_VIEW`, `BRANDING_VIEW`, `BRANDING_MANAGE`, `API_KEYS_MANAGE` | `OrgPermission` catalogue (M2-02, extended by M4-02/M5-02); enforced in services such as the customer billing controller via `requireOrgPermission` |
| API keys | `jobs:read` in v1, branch-bound | `ApiKeyService.java`, `ApiKeyAuthenticationFilter.java:121` |

### 4.3 Route matcher split (first match wins)

`SecurityConfig.java:104-147`:

1. Public: auth login/refresh/2fa/password, delivery webhooks, **billing webhooks (ordered before the billing rule)**, SSO GET, health and docs.
2. `/actuator/prometheus` -> `PLATFORM_ADMIN` or `PLATFORM_OWNER` (`:125-126`).
3. Public reads: `/r/**`, `/report/**`, `/reset-password`, `/api/v1/public/**`, i18n languages.
4. API-key read group on workshop job GETs (`:134-135`).
5. `/api/v1/platform/billing/**` -> OWNER+BILLING; GET `/api/v1/platform/**` -> owner/billing/support; other `/platform/**` -> OWNER only; `/workshop/**` -> WORKSHOP_ADMIN; `/technician/**` -> TECHNICIAN; anything else authenticated.

At the edge every actuator path except health is 404 (`deploy/proxy/Caddyfile:52-59`), so Prometheus is never served publicly.

### 4.4 Tenant resolution

`CurrentUserService.require` (`:84-200`) validates the scope claim's shape, matches it against the refresh-token row, then checks the claimed role against the role actually held for that org/branch. Branch access is the union of active branch memberships and org coverage (OWNER/ADMIN: every active branch; AREA_MANAGER: assigned branches only) (`:222-273`). Suspended organisations fail every scope (`:339-343`); public report links never pass through this service. API-key principals get exactly one branch and no platform/org authority (`:202-220`).

### 4.5 SSO (OIDC, per organisation)

The authorize state is random, stored only as a SHA-256 hash with the nonce (10-minute TTL), and consumed by one atomic UPDATE, so a replayed state loses (`SsoLoginState.java:17-20,31-38`, `SsoLoginStateRepository.java:14-21`). ID tokens must use an asymmetric algorithm from a fixed allowlist (never `none` or HMAC), verify against JWKS, exact issuer, audience, expiry and a constant-time nonce (`IdTokenVerifier.java:29-37,42-45`).

### 4.6 Deliberately absent: 2FA

Two-factor authentication is **not implemented by founder decision** (2026-12-10, [`00-decisions.md`](../../enterprise-plan/00-decisions.md) "DECISION CHANGE: NO 2FA"); the server TOTP code is dormant. This is accepted risk R-2FA in §7.3.

## 5. Data classification

| Class | Examples | Stored | Protection (evidence) |
|---|---|---|---|
| Customer PII | name, phone, email | MySQL `inspection_jobs` | AES-GCM envelope encryption (`InspectionJob.java:51-61`, `PiiCrypto.java:84-101`); key ring with env-only keys (`PiiCipher.java:12-30`) |
| Vehicle identifiers | VIN, plate | MySQL | Encrypted as above (`InspectionJob.java:72-78`); make/model/year are not PII |
| Evidence | photos, video, signature | Filesystem | Per-org storage prefixes; EXIF stripped on derivatives (fulltest fixes, [`CERTIFICATE.md`](../fulltest/CERTIFICATE.md)); 50MB caps (decision #10) |
| Credentials | passwords, refresh tokens, API keys, SSO client secret, device tokens | MySQL | Argon2; SHA-256 hashes; AES-GCM `SecretCipher` (M5-01/M5-07) |
| Public report capability | `/r/{token}` | MySQL hash only | 32-byte SecureRandom token, SHA-256 at rest (`ReportTokenService.java:14-30`, `PublicReportService.java:111`) |
| Tenant metadata | org/branch/memberships/jobs | MySQL | Scoped by `CurrentUserService`; only the API reaches the DB |
| Audit | `platform_audit_events` | MySQL | Single writer (M2-02); never purged by retention (M6-09) |
| Backups | DB dump + storage tar | Ops target | AES-256 encryption, key in the ops vault ([`BACKUP-RESTORE.md`](../../../deploy/BACKUP-RESTORE.md)) |
| Logs | ECS JSON | Console/aggregation | No request bodies or headers; PII sanitizer (M6-08) |

Tenant boundary: the organisation is the top boundary; the branch is the operational boundary for workshop data. Platform scope is the only cross-tenant authority, held by `PLATFORM_*` roles.

## 6. Threat model (STRIDE-lite)

Assets: A1 customer/vehicle PII and evidence; A2 tenant isolation; A3 credentials/session tokens; A4 platform console authority; A5 public report links; A6 webhook/billing secrets; A7 backups; A8 availability.
Trust boundaries: TB1 internet -> Caddy; TB2 Caddy -> API (private network); TB3 API -> MySQL/storage; TB4 API -> external providers/IdP; TB5 technician device (offline store) -> API; TB6 platform vs org vs branch scopes.

| ID | STRIDE | Threat | Existing controls (evidence) | Residual risk |
|---|---|---|---|---|
| TH-01 | Spoofing | Credential stuffing / brute force on login | Argon2, password policy, 5-failure/15-min lockout, 30 logins per 10 min per IP (`AuthRateLimitFilter.java:65-75`, `User.java:177-191`) | No 2FA (accepted R-2FA); password reuse |
| TH-02 | Spoofing | Forged/edited JWT | HS256 env secret >=32 bytes, issuer check, per-request user+session check (`SecurityConfig.java:38-57`, `CurrentUserService.java:84-139`) | Stolen token usable until the 15-min TTL; secret compromise |
| TH-03 | Spoofing | Rate-limit bypass by X-Forwarded-For spoofing | `ClientIpResolver.java:33-52` trusts XFF only for configured proxy hops | Wrong `TRUSTED_PROXY_HOPS` in a deployment |
| TH-04 | Spoofing | SSO state/code replay, IdP mix-up | Hashed single-use state, constant-time nonce, algorithm allowlist, exact issuer/audience (`IdTokenVerifier.java:29-45`) | Misconfigured org SSO; IdP compromise |
| TH-05 | Tampering | Cross-tenant IDOR (org/branch) | Server-resolved scope, no client tenant ids, neutral 404s (`CurrentUserService.java:84-200`), isolation suites (M1-03/M3-06/M6-09 rows) | One missed endpoint check - the tester's main target |
| TH-06 | Tampering | Privilege escalation via role claim | Signed JWT; claim must equal the effective role (`CurrentUserService.java:141-151,182-194`); matcher split (`SecurityConfig.java:136-146`) | Legacy `PLATFORM_ADMIN` grace until token expiry |
| TH-07 | Tampering | API-key theft/abuse | SHA-256-only storage, prefix display, 60/min per key, scope map, branch-bound, immediate revoke (`ApiKeyService.java:41-43,159-222`, `ApiKeyRateLimiter.java:24-49`) | Key leaks on the customer side; rotate |
| TH-08 | Repudiation | Admin denies an action | `platform_audit_events` single writer (M2-02); audit never purged (M6-09) | No tamper-evident chain; DB access is trusted |
| TH-09 | Information disclosure | Public report token guessing/enumeration | 256-bit token, hash lookup, 240/min per IP (`ReportTokenService.java:14-30`, `PublicReportRateLimitFilter.java:29-53`) | Link sharing (capability by design); token in URL can leak via referrer |
| TH-10 | Information disclosure | PII exposure at rest / in logs / in exports | AES-GCM columns, log sanitizer (M6-08), OWNER-only export with a single-use link (M6-09) | Backup key custody (Q90); screenshots/support copies |
| TH-11 | Information disclosure | Secrets in repo/CI | Env-only config, prod placeholder guard (`ProductionSafetyGuard.java:50-107`), gate ratchet | History purge deferred (M0-02 exception) |
| TH-12 | Denial of service | Upload/body flooding | 60MB proxy cap (`Caddyfile:40-42`), 50MB app caps, disk guards, per-IP limits | No proxy-level rate limit; single host capacity |
| TH-13 | Elevation | Platform sub-role overreach | Billing-first matchers, support GET-only, actuator locked (`SecurityConfig.java:104-147`, `Caddyfile:52-59`) | Legacy grace; mis-scoped new endpoints |
| TH-14 | Elevation | Webhook forgery | Inbound HMAC constant-time (`DeliveryWebhookService.java:88-102`), billing webhook matcher ordered first (`SecurityConfig.java:110-114`), outbound HMAC (`WebhookSigner.java:29-35`) | Blank secret in dev (E-05) |
| TH-15 | Tampering/Info | Supply chain (dependency/image) | Pinned images and actions (M6-04/M6-07 gates) | **No scanner in CI** (G-01) - unknown CVEs |

## 7. Known findings, accepted risks, deferred items

### 7.1 Input pack (already audited - do not re-create)

- AUDIT.1: [`EXECUTIVE.md`](../audit-2026-12/EXECUTIVE.md) - verdict "SOUND CORE, READY WITH CAVEATS", 817 API cases; top findings included committed dev secrets, unreachable template approval and an error-less OpenAPI.
- AUDIT.2 / CERT.1: [`audit2/EXECUTIVE.md`](../audit-2026-12/audit2/EXECUTIVE.md) - CERTIFIED; caveats closed. Per-fix proof: [`FIX1-VERIFY.md`](../audit-2026-12/audit2/FIX1-VERIFY.md), [`FIX2-VERIFY.md`](../audit-2026-12/audit2/FIX2-VERIFY.md), [`FIX3-VERIFY.md`](../audit-2026-12/audit2/FIX3-VERIFY.md), [`FIX4-VERIFY.md`](../audit-2026-12/audit2/FIX4-VERIFY.md).
- FULLTEST: [`CERTIFICATE.md`](../fulltest/CERTIFICATE.md) - S1-S13 scoreboard; still partial: S2 mutation, S7 edges, S8 human screen-reader, S13 i18n.
- Localization readiness: [`L6-READINESS.md`](../loc-simplification/L6-READINESS.md) - 14 covered / 1 blocked (staging) / 0 failed.

### 7.2 Residual issue-register rows (security-relevant)

The register is authoritative: [`issue-register.md`](../../enterprise-plan/issue-register.md). Rows still carrying no CLOSED marker that a tester should know (status as recorded at pack time - check the register before the engagement):

| Row | What | Severity | Note |
|---|---|---|---|
| E-05 | Delivery webhook with a blank secret rejects opaquely | low | Dev-only default; the prod boot guard refuses blank |
| B-G7 | SMS/WhatsApp real providers | medium | Register row still open; HTTP providers shipped (M5-05/M5-06) with a logging dev fallback; vendor choice (Q88) remains |
| J-09 | Technician job-create abuse limit | medium | Design closed; the 20/h limiter is implemented (JC-01/JC-02) |
| R-3 | Old printed QR/emailed links after host migration | medium | Dual-host resolution is an M4 item (register row; card numbering has shifted) |
| B-G5 | Legacy jobs path | medium | 410 flip is evidence-gated (M2-05, M6-10) |

### 7.3 Accepted risk R-2FA - no two-factor authentication

Decision 2026-12-10 ([`00-decisions.md`](../../enterprise-plan/00-decisions.md)). Compensating controls kept per the decision: 12+ character password policy with character classes, 5-failure/15-minute lockout, per-IP auth rate limiting with the XFF fix, forgot/reset flow, 15-minute access tokens with refresh rotation and reuse detection.

Risk statement: a phished or reused password yields a full session for that role. Accepted by the founder. Per-org OIDC SSO is the mitigation path for enterprise customers (authentication moves to the IdP). Tester: do not report "2FA missing" as a new finding; report real bypasses (lockout bypass, rate-limit bypass, token theft paths) instead.

### 7.4 Deferred by design

- M6-10 legacy drops: tooling done; the drops wait for the M2-05 >=14-day zero-call evidence window ([`LEGACY-DROP-RUNBOOK.md`](../m6-10/LEGACY-DROP-RUNBOOK.md)).
- M4-04 deployment ops: DNS/wildcard TLS/subdomain runtime proof is ops (Q86); the code side is done.
- Push client SDK (technician): the server push API is ready; the client plugin needs founder sign-off (M5-07 row in [`PROGRESS.md`](../../enterprise-plan/PROGRESS.md)).
- Platform app UI for retention/export/delete: console follow-up (M6-09).

### 7.5 Readiness gaps (UNPROVEN or absent)

| ID | Item | Status | Action |
|---|---|---|---|
| G-01 | Dependency/image scanning in CI | ABSENT (`grep` of `.github/` on 2026-12-18 finds no trivy/grype/dependency-check) | Add a scanner to CI (follow-up; not in this docs-only card) |
| G-02 | Proxy-level rate limits | ABSENT (`Caddyfile` has body limits only) | App limiters are the current control; add proxy limits at ops if needed |
| G-03 | TLS rating (A) | UNPROVEN | Needs the live staging host (Qualys/sslyze) |
| G-04 | Timed restore drill on staging | UNPROVEN | Scripts and runbook exist; the drill needs the host ([`BACKUP-RESTORE.md`](../../../deploy/BACKUP-RESTORE.md)) |
| G-05 | Playwright journeys on staging | BLOCKED | [`L6-READINESS.md`](../loc-simplification/L6-READINESS.md) row 15 - needs the M6-03 host |
| G-06 | DPA template, subprocessor list, 72h breach runbook | OWNER: founder/legal | Q94 ([`open-questions.md`](../../enterprise-plan/open-questions.md)) |
| G-07 | Break-glass OWNER recovery drilled | NOT DRILLED | M2-01 shipped documentation only; [`GO-LIVE-GATE.md`](../../enterprise-plan/GO-LIVE-GATE.md) S6 open |
| G-08 | No 2FA | ACCEPTED RISK | R-2FA (§7.3) |

## 8. Remediation trail

1. AUDIT.1 (2026-12) - full API/UI/data audit with a defect list ([`EXECUTIVE.md`](../audit-2026-12/EXECUTIVE.md)).
2. FIX.1-FIX.4 - every audit caveat fixed and re-verified with DB assertions ([`FIX1-VERIFY.md`](../audit-2026-12/audit2/FIX1-VERIFY.md) to [`FIX4-VERIFY.md`](../audit-2026-12/audit2/FIX4-VERIFY.md)); AUDIT.2 certified `v0.4.0-certified`.
3. FULLTEST - 13-criterion regression wave with a public scoreboard ([`CERTIFICATE.md`](../fulltest/CERTIFICATE.md)).
4. Localization simplification L0-L6 - bundled ARB migration with a final matrix ([`L6-READINESS.md`](../loc-simplification/L6-READINESS.md)).
5. M6 hardening - proxy/TLS config, encrypted backups, staging overlay, image pipeline, worker leases, observability, error tracking, retention/export/delete, legacy-drop tooling ([`M6-scale-ops.md`](../../enterprise-plan/M6-scale-ops.md), [`PROGRESS.md`](../../enterprise-plan/PROGRESS.md)).
6. This pack - readiness consolidation for an external engagement.

## 9. Test accounts and staging setup

### 9.1 Roles to provision

| App | Role | Purpose |
|---|---|---|
| platform_admin_app | `PLATFORM_OWNER` | Full writes; break-glass scenario |
| platform_admin_app | `PLATFORM_BILLING` | Billing console (writes on billing paths only) |
| platform_admin_app | `PLATFORM_SUPPORT_RO` | Read-only console (must get 403 on writes) |
| workshop_admin_app | `ORG_OWNER` | Org admin incl. branding, API keys, billing view |
| workshop_admin_app | `ORG_ADMIN` | Org admin without owner-only guards |
| workshop_admin_app | `AREA_MANAGER` | Branch-scoped org role |
| workshop_admin_app | `WORKSHOP_ADMIN` (branch) | Branch operations |
| workshop_admin_app / technician_app | `TECHNICIAN` | Field flow; must be rejected by the workshop console |
| API client | API key with `jobs:read` | Key authentication, scope and branch binding |

### 9.2 Seeded accounts

[`STAGING.md`](../../../deploy/STAGING.md) §6 seeds `platform@truereport.test` and `platform.b@truereport.test` (platform OWNER), `admin.a@truereport.test` (workshop A admin -> ORG_OWNER), `admin.b@truereport.test` (workshop B admin), `tech.a@truereport.test` (technician). The password comes from `STAGING_DEV_SEED_PASSWORD` (env only - never written in a document). Set `STAGING_DEV_SEED_ENABLED=false` after the first boot for a stable dataset. Staging runs the `dev` profile while seeding; use the `prod` parity boot to test production-profile behaviour ([`STAGING.md`](../../../deploy/STAGING.md) §6/§11).

### 9.3 Manual provisioning (no helper script)

No seed script ships with this pack. Reason: the dev seeder is env-gated and creates only the fixed set above; BILLING/SUPPORT_RO and ORG_ADMIN/AREA_MANAGER accounts are created through authenticated console/API calls whose request shapes are not a stable CLI contract, and a script could not be tested here (the staging host is ops). Steps:

1. Bring staging up and seed per [`STAGING.md`](../../../deploy/STAGING.md) §3-§6.
2. Sign in to the platform app as a seeded OWNER and create the platform sub-role accounts (staff -> create platform admin -> choose the role).
3. Create/assign the org users (ORG_ADMIN, AREA_MANAGER) and a branch-only WORKSHOP_ADMIN from the workshop console.
4. As ORG_OWNER create an API key with `jobs:read` bound to a branch; keep the secret only in the tester's vault.
5. For SSO, configure one org's IdP (platform console -> organisation -> SSO) against a test IdP; secrets stay in the environment/console.
6. Reset or wipe between waves per [`STAGING.md`](../../../deploy/STAGING.md) §8.

### 9.4 Credential handling

No real credentials exist in this repository; staging passwords are env-only; tester accounts are disposable; rotate every staging secret after the engagement ([`STAGING.md`](../../../deploy/STAGING.md) §8).

## 10. Tester checklist

| Area | Try | Expected |
|---|---|---|
| Auth | Password spray, lockout bypass, refresh replay, JWT tampering (`alg`, `role`, `wid`, `oid`, `scope`), expired token | 401/429, family revoked on replay, claim edits rejected |
| Tenancy | Cross-org/cross-branch ids in every path/body/query, object ids from another tenant, platform token on org routes and vice versa | Neutral 404/403; no data leak |
| Roles | BILLING on master-data writes, SUPPORT_RO on any write, branch roles on org routes, org roles on branch routes | 403 per the matcher split |
| Upload | Oversized body (>50MB file, >55MB request, >60MB proxy), wrong magic bytes, path traversal in filenames, cross-tenant evidence ids | 413/422; no file outside the org prefix |
| Public links | Token enumeration, expired/revoked links, suspended org links (must stay readable per decision #9), rate limit | 404/429; no PII beyond the published report |
| Webhooks | Forged delivery/billing callbacks with and without signature, replay | 401; no state change |
| API keys | Revoked/expired key, wrong scope, org-wide key on a branch endpoint, cross-org revoke | 401/403/404 |
| SSO | State replay, nonce mismatch, wrong issuer/audience, `none`/HS256 ID token | Rejected before any session |
| Platform console | Sub-role overreach, actuator access, org cross-reads | 403/404; `/actuator/prometheus` not public |
| Rate limits | Login, public report, API key, job create, delivery/recipient limits | 429 with Retry-After |
| Data rights | Export as non-owner, foreign-org export/delete, typed-slug mismatch, legal hold | 403/404/409 |
| Client | Secure storage content, offline DB after sign-out/switch, deep links/WebView (none exist) | No token/PII left behind |
| Logs | Trigger errors and inspect what reaches the log/error tracker | No bodies, headers, PII or secrets |

### 10.1 §J checklist status (from [`M6-scale-ops.md`](../../enterprise-plan/M6-scale-ops.md) §J)

| §J item | Status | Where |
|---|---|---|
| Secret rotation rehearsed quarterly | OPS - rotation executed (M0-02, `main@1956a20d`); quarterly rehearsal has no record | PROGRESS M0-02 row |
| Dependency+image scans in CI | **GAP** | G-01 |
| Authz matrix tests green | PARTIAL - matrix documented and scope/isolation suites exist; not re-run here | [`AUTHZ-MATRIX.md`](../audit-2026-12/AUTHZ-MATRIX.md) |
| Rate limits at proxy + app | PARTIAL - app yes, proxy no | G-02 |
| TLS config A-rated | UNPROVEN - needs the live host | G-03 |
| Backups encrypted + restore drill record | PARTIAL - mechanism + runbook; timed drill on the host pending | G-04 |
| Error pages leak nothing | ADDRESSED | `application.yml:8-10` |
| Public-report limiter + token entropy review | ADDRESSED | §4/§5 above |
| Scope doc + RoE + test tenants | ADDRESSED by this pack | §2, §9-§12 |
| PDPL/GDPR DPA, subprocessors, breach runbook | OWNER: founder/legal | G-06 |
| Break-glass OWNER procedure tested | NOT DRILLED | G-07 |

## 11. Rules of engagement (complete before the engagement)

| Item | Placeholder |
|---|---|
| Test window | `<start - end, timezone>` |
| Source IPs to allowlist | `<tester egress IPs>` |
| Environments | Staging only; production explicitly forbidden |
| Destructive tests | Not allowed without written approval; data is disposable but the host is shared with production |
| Stop condition | A critical finding (data loss, RCE, auth bypass) is reported within `<N hours>` |
| Data handling | Tester data is deleted after the retest; no customer data leaves the staging environment |
| Evidence | Screenshots/requests kept encrypted; no secrets in reports |
| Retest | Included for fixed items `<date>` |

## 12. Reporting expectations

- One finding per item: title, severity (CVSS 3.1 or Critical/High/Medium/Low), component/endpoint, reproducible steps, impact, evidence, remediation advice.
- Expected-but-not-findings: neutral 404s for foreign tenant ids, 429s under load, legacy `PLATFORM_ADMIN` grace behaviour, missing 2FA (accepted R-2FA), fake SMS/WhatsApp providers (B-G7).
- Known findings in §7 may be referenced, not duplicated.
- Deliverables: executive summary, technical report, retest of fixed items.
- Go-live bar: [`GO-LIVE-GATE.md`](../../enterprise-plan/GO-LIVE-GATE.md) S4 - criticals and highs fixed.

## 13. Contacts

| Role | Placeholder |
|---|---|
| Engagement owner | `<founder / security lead>` |
| Technical contact | `<engineer>` |
| Emergency / stop | `<phone>` |
| Report delivery | `<secure channel / PGP key>` |
