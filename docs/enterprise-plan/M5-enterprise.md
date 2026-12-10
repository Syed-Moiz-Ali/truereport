Status: DRAFT, last updated 2026-12-10

# MODULE M5 — Enterprise Features: OIDC SSO (design + fast-follow), API Keys, Outbound Webhooks, SMS/WhatsApp/Push, Payment Gateway Go-Live, Q49 Checkpoint

Preconditions: M1–M4 merged (org model/JWT v2, platform roles, billing seam
M3-08, branding). NO-2FA decision stands everywhere in M5 (SSO may bring
IdP-side MFA, platform enforces none). **M5 must not change billing logic**
beyond the gateway card plugging into the M3 seam.

## A. Current state (verified)

- **Auth:** password+JWT only. OAuth2 resource-server with HS256 shared secret;
  authorities from JWT `role` claim (`shared/security/SecurityConfig.java:64-70`).
  No OIDC login, no SAML (**NOT FOUND** greps). TOTP code dormant (NO-2FA decision).
- **API keys:** none. Only key material in repo config is LibreTranslate's.
- **Outbound events:** **no server outbox exists** — `platform_outbox_events`
  table (V100) has **zero writers** in current Java (grep-verified this pass;
  earlier audit claim of an OutboxService was wrong). Cross-module effects today
  are direct service calls + DB notifications.
- **Webhooks inbound only:** delivery provider callbacks HMAC-verified
  (`delivery/DeliveryWebhookService.java:36,48-98` pattern to reuse outbound).
- **Delivery registry seam exists:** channels EMAIL/SMS/WHATSAPP
  (`delivery/DeliveryProviderRegistry.java:19`), bean-per-channel resolution
  (`:33-66`, SMS/WhatsApp require bean named lowercase channel), no silent
  fallback (`:11-15`). Only SMTP + Fake providers exist.
- **Push:** none (no Firebase/FCM/APNs deps in `server/pom.xml` nearby greps;
  no device-token storage).
- **Payments:** M3 seam only (manual provider + webhook skeleton).
- **Entitlements:** M3 counters/plans exist by M5 (assumed per plan).

## B. Gap list

| Kind | Items |
|---|---|
| Missing | OIDC login; API keys; outbound webhook delivery; SMS/WhatsApp/push providers; device tokens; gateway implementation; plan feature columns |
| Partial | Delivery registry/channel list exists (channels advertised unconfigured today — B-G7); webhook HMAC pattern inbound only |
| Needs refactor | None structural — all new modules plug into seams (registry, CurrentUserService scope checks, M3 counters) |
| Keep as is | Password login fallback always (SSO is additive); dormant TOTP untouched |

## C. Target design

1. **OIDC SSO per organisation (design now, build fast-follow):** each org may
   configure one IdP (issuer URL, client id, client secret — encrypted at rest via
   SecretCipher). Login flow: subdomain preselects org → "Continue with SSO" →
   Spring OAuth2 client dynamic chase of stored issuer discovery → callback maps
   IdP `sub`+verified email to existing user (link table `org_sso_identities`),
   then M1 scope resolution issues first-party JWT (existing refresh families).
   Password login remains always available (fallback + break-glass org admins).
   JIT provisioning: off in v1 (admin must pre-create memberships; email match only).
2. **API keys:** org-owned, hashed at rest (SHA-256 like refresh tokens), prefix
   `tr_` + key id for identification, scopes per key, optional expiry, rotation =
   create new + revoke old (overlap window), `last_used_at` + ip_hash updated
   throttled (≤1/min/key write). Key auth = separate filter before JWT: resolves
   org scope; workshop-scoped keys additionally bound to one branch.
3. **Outbound webhooks:** transactional outbox built new — writers inside job/report
   txs append events; deliverer scheduler POSTs HMAC-signed payloads per subscription
   with exponential backoff, dedupe by event id, dead-letter after 8 attempts.
   Reuses the *table* `platform_outbox_events` (V100) after reading its exact schema (Q33 closure in card).
4. **Providers:** SMS + WhatsApp as new `DeliveryProvider` beans (vendor-agnostic
   HTTP config via env: endpoint + key names only; vendor choice is founder Q-item);
   push as separate `PushService` (FCM/APNs behind one interface, device-token table).
   All gated by plan features (§D) and per-org monthly caps via M3 counters.
5. **Gateway go-live:** implements M3 `PaymentProvider` for chosen vendor
   (Razorpay or Stripe — founder picks, Q79 carried), webhook signature verify,
   writes go through M3 `SubscriptionService` only (no billing logic duplication).

## D. Data model (Flyway V175+; renumber by merge order after M4's V174)

| Version | Table | Spec |
|---|---|---|
| V175 | `org_sso_configs` | `organisation_id PK/FK`, `issuer_url VARCHAR(255) NN`, `client_id VARCHAR(190) NN`, `client_secret_enc VARBINARY(512) NULL`, `enabled BOOLEAN NN DEFAULT FALSE`, `created_by`, audit cols. One IdP per org v1 |
| V175 | `org_sso_identities` | `id BINARY(16) PK`, `organisation_id FK`, `user_id FK`, `provider_subject VARCHAR(190) NN`, `UNIQUE(organisation_id, provider_subject)`, `UNIQUE(organisation_id,user_id)` |
| V176 | `api_keys` | `id BINARY(16) PK`, `organisation_id FK NN`, `workshop_id BINARY(16) NULL FK` (null = org-wide read), `name VARCHAR(120)`, `key_prefix VARCHAR(12) NN` (public id), `key_hash BINARY(32) NN UNIQUE`, `scopes VARCHAR(255) NN` (csv: `jobs:read,jobs:create,reports:read`), `expires_at NULL`, `revoked_at NULL`, `last_used_at NULL`, `last_used_ip_hash BINARY(32) NULL`, `created_by`, audit cols, index `(organisation_id, revoked_at)` |
| V177 | `plans` feature columns | `sso_enabled BOOLEAN NN DEFAULT FALSE`, `api_keys_enabled BOOLEAN NN DEFAULT FALSE`, `webhooks_enabled BOOLEAN NN DEFAULT FALSE`, `sms_enabled BOOLEAN NN DEFAULT FALSE`, `whatsapp_enabled BOOLEAN NN DEFAULT FALSE`, `push_enabled BOOLEAN NN DEFAULT TRUE` — seeded: SSO Enterprise; API keys Growth+; webhooks Growth+; SMS Growth+; WhatsApp Enterprise; push all (proposed, founder-confirm in M5 review) |
| V178 | `webhook_subscriptions` + `webhook_deliveries` | subs: `id, organisation_id FK, url VARCHAR(500), secret_enc VARBINARY(512), events VARCHAR(255) csv, active BOOLEAN, created_by`; deliveries: `id, subscription_id FK, event_id VARCHAR(64) NN UNIQUE` (dedupe), `event_type, payload_json, status CHECK IN ('QUEUED','SENT','FAILED','DEAD')`, `attempts INT`, `next_attempt_at`, `last_response_code` |
| V179 | `device_tokens` | `id BINARY(16) PK`, `user_id FK`, `organisation_id FK`, `platform VARCHAR(16) CHECK ANDROID/IOS/WEB`, `token_enc VARBINARY(1024) NN` (SecretCipher), `UNIQUE(user_id,platform,token_hash)` — add `token_hash BINARY(32)` for dedupe without decrypt |

## E. Backend design

- **OIDC:** `SsoConfigService` (platform-admin-managed config CRUD is platform-app;
  org admins may *enable* SSO only when config exists — founder may restrict to
  platform-only in M5 review, default: config by PLATFORM_OWNER, enable by ORG_OWNER),
  `SsoLoginService` (discovery fetch cached 1h, state/nonce in short-lived signed
  cookie or server sessions table — reuse refresh-family pattern), identity linking tx.
  New endpoints under `/auth/sso/**` (+ client-redirect browser flow; mobile apps use
  system browser → deep link back with code+state — **UNCLEAR** app-link scheme, card decides).
- **API key filter:** `ApiKeyAuthenticationFilter` before JWT bearer: `X-API-Key`
  → hash lookup (prefix index) → builds Authentication with org scope + key scopes as
  authorities (`APIKEY_JOBS_READ`…); `CurrentUserService` gains key-principal path
  (no user/session; workshop binding checked per request). Rate limit per key:
  env `API_KEY_RATE_PER_MIN` default 60, in-memory token bucket per key id (M6 externalise).
- **Webhooks:** `OutboxWriter` (called inside job/report txs — approve/reject/complete/publish/
  job-created events), `WebhookDeliverer` scheduler (30s tick, claim rows FOR UPDATE SKIP LOCKED style
  via status flip), HMAC SHA256 header `X-TrueReport-Signature` over
  `eventId.timestamp.payload` (pattern from `DeliveryWebhookService.java:88-98`),
  backoff 1m/5m/30m/2h/8h…, dead after 8.
- **Providers:** `SmsHttpProvider implements DeliveryProvider` name=`sms`;
  `WhatsAppHttpProvider` name=`whatsapp` (registry contract `:43-65`); both check plan
  feature + monthly cap via M3 counters before send, map vendor errors to
  `DeliveryResult` failures (never fake-success). `PushService.sendToUser(userId, orgId, title, body, data)`
  resolving FCM/APNs by platform; token register/unregister endpoints for technician app.
- **Gateway:** `RazorpayPaymentProvider` xor `StripePaymentProvider` behind M3 interface;
  webhook controller verifies signature then delegates to `SubscriptionService` events —
  zero billing-rule duplication.

## F. API contract (new surface only)

| Endpoint | Auth | Notes |
|---|---|---|
| `GET /auth/sso/{orgSlug}/login` → redirect | public | starts IdP flow |
| `GET /auth/sso/callback` | public (state) | links identity, issues internal session (redirect to app) |
| `POST/GET/DELETE /org/api-keys[/{id}]`, `POST /org/api-keys/{id}/revoke` | ORG_OWNER/ORG_ADMIN | create returns secret **once**; list shows prefix+last-used only |
| `POST/GET/DELETE /org/webhooks[/{id}]`, `POST /org/webhooks/{id}/test` | ORG_OWNER/ORG_ADMIN | test sends signed ping event |
| `POST /technician/devices` / `DELETE /technician/devices/{id}` | TECHNICIAN | push token register/unregister (hashed dedupe) |
| `POST /platform/billing/webhooks/{provider}` | public+HMAC | gateway callbacks (M3 seam go-live) |
| API-key-authenticated reuse of existing groups | API key scopes | `jobs:read` GET jobs; `jobs:create` tech-create endpoint semantics with key-bound branch |

Error compat: API-key failures use same problem shape (`401 API_KEY_INVALID`, `403 API_KEY_SCOPE`, `429 API_KEY_RATE_LIMITED`).

## G. Business rules (testable)

1. Password login always works (SSO is additive); suspended org blocks SSO start too (403 page).
2. SSO identity linking: verified email match + manual link confirmation on first SSO login when user exists w/o identity row; never auto-merge on email alone if multiple users share it (impossible: global unique email) — conflict → support path error.
3. API key secret shown once; stored only hashed; revoked keys fail immediately (per-request DB check, ≤15s cache).
4. Key scopes checked per endpoint; branch-bound key cannot call other branch (404 neutral).
5. Webhook event ids stable/deduped: same event never delivered twice successfully; receivers can dedupe on `event_id`.
6. SMS/WhatsApp: plan feature off → channel hidden in workshop UI (registry `availableChannels` already filters by bean presence — plan gate adds org filter); monthly cap hit → delivery marked FAILED with `PLAN_CAP` reason, job/report delivery by email still offered.
7. Push tokens: re-login replaces token for (user,platform); sign-out unregisters (best-effort).
8. Gateway webhooks: signature-invalid → 400 no state change; duplicate deliveries idempotent via provider_event_id unique.
9. Q49 checkpoint output: recorded decision in 00-decisions (default: no platform 2FA; SSO covers customers; re-evaluate at first enterprise security review).

## H. Background jobs / events / schedulers

- `WebhookDeliverer` (30s), `SsoDiscoveryCache` (1h, in-memory), existing schedulers unchanged.
- Events emitted to outbox: JOB_CREATED (source), JOB_COMPLETED, JOB_APPROVED, JOB_REJECTED, REPORT_READY (documents ready), DELIVERY_SENT (reuse delivery ids).

## I. Client work per app

| App | Changes |
|---|---|
| workshop_admin | Org settings: API keys section (create/list/revoke, scope picker — OWNER/ADMIN), Webhooks section (subscriptions CRUD + test ping), SSO status card (configured? enabled toggle by OWNER). Plan-gated visibility per §D features |
| technician | Push token registration on login (FCM/APNs token → POST /technician/devices), unregister on sign-out; notification inbox already exists — push deep-links to job |
| platform_admin | SSO config screens per org (issuer/client/secret write-only), API-key metadata list (no secrets), webhook delivery inspector (attempts/errors), gateway status card |

## J. Security and tenancy (authz additions)

| Surface | TECHNICIAN | WORKSHOP_ADMIN | AREA_MANAGER | ORG_ADMIN | ORG_OWNER | PLATFORM_OWNER | PLATFORM_BILLING | PLATFORM_SUPPORT_RO |
|---|---|---|---|---|---|---|---|---|
| SSO config write | ✗ | ✗ | ✗ | ✗ | enable only | ✓ | ✗ | ✗ |
| API keys manage | ✗ | ✗ | ✗ | ✓ | ✓ | read metadata | ✗ | read metadata |
| API key call (jobs:create, branch-bound) | — | — | — | — | — | — | — | — (key principal, scope-checked) |
| Webhooks manage | ✗ | ✗ | ✗ | ✓ | ✓ | read | ✗ | read |
| SMS/WhatsApp send (via delivery) | ✗ | ✓ plan-gated | ✓ assigned branches, plan-gated | ✓ | ✓ | ✗ | ✗ | ✗ |
| Gateway webhooks | public+HMAC (all) | | | | | | | |

Abuse limits: API key 60/min default (env), webhook deliveries ≤5/s/subscription, SMS/WhatsApp monthly caps via counters, SSO login attempts inherit M0-07 auth limiter scope.

## K. Observability

Counters: `sso.login{result}`, `apikey.auth{result}`, `webhook.deliveries{status}`, `push.sent{platform}`, `sms.sent{}`. Alerts: webhook dead-letter >0 for >1h; gateway webhook signature failures spike.

## L. Tests

- OIDC: fake IdP (WireMock-style test server) happy path + email mismatch + suspended org + password fallback still works; linking idempotency.
- API keys: create→use→revoke lifecycle; scope denial; branch-bound key cross-branch 404; hash-only storage assertion (DB scan for plaintext prefix).
- Webhooks: receiver fixture asserts signature + dedupe on redelivery; backoff schedule; dead-letter after 8; outbox row created in same tx as job approve (rollback leaves none).
- Providers: registry resolves sms/whatsapp beans; plan-off hides channels; cap blocks 2,501st Growth SMS; push token register→send→unregister with fake FCM/APNs endpoints.
- Gateway: stub vendor webhook (signed fixture) → subscription ACTIVE via M3 service; bad signature → 400 no-op; duplicate event → idempotent.

## M. Rollout

Order: M5-02 keys (self-contained) → M5-04 webhooks → M5-05/06/07 providers →
M5-01 SSO config+design → M5-09 SSO build (fast-follow, may trail) → M5-08 gateway (when founder picks vendor).
Env names only: `API_KEY_RATE_PER_MIN`, `SMS_PROVIDER_URL`, `SMS_PROVIDER_KEY`, `WHATSAPP_PROVIDER_URL`, `WHATSAPP_PROVIDER_KEY`, `FCM_SERVER_KEY`/APNs key names (assigned at build), `PAYMENT_PROVIDER`, gateway secret names (assigned at M5-08), `SSO_*` none (per-org DB config).
Feature gating = plan columns (§D V177) — no runtime flags needed beyond plan edits by BILLING/OWNER.
Rollback: per-feature disable via plan columns; keys/webhooks rows remain inert when plan off.

## N. Acceptance criteria

☐ SSO (when built): IdP login → scoped JWT; password fallback intact; suspended org denied ☐ API key lifecycle + scope/branch binding + rate limit proven ☐ Webhook delivered signed to fixture receiver; retry/dead-letter proven; outbox tx-safety proven ☐ SMS+WhatsApp send via real provider sandboxes; plan gates + caps proven ☐ Push reaches technician device token via fake transport; sign-out unregisters ☐ Gateway stub→live swap behind seam with signature tests ☐ Q49 checkpoint recorded in 00-decisions ☐ No billing-rule changes outside gateway card (diff review)

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M5-01 | SSO schema + platform config (design landed) | V175 tables; config CRUD (platform) | M1 auth flow; SecretCipher | Flyway V175; sso services/controllers; platform screens | Config write-only secret; enable toggle rules §E; audit |
| M5-02 | API keys backend | V176; key auth filter; scope checks | refresh-token hashing pattern; CurrentUserService | api_keys table; filter; CRUD endpoints | Hash+prefix; last-used throttle; rate limit env |
| M5-03 | API keys + webhooks admin UI (workshop) | Org settings sections (§I) | workshop settings | workshop app | Keys CRUD (secret-once dialog), subscriptions CRUD + test ping |
| M5-04 | Outbound webhooks + outbox writers | V178; writers in job/report txs; deliverer | V100 outbox schema first (Q33); HMAC pattern `DeliveryWebhookService.java:88-98` | jobs/reports hooks; scheduler | Claim/backoff/dead-letter; fixture-receiver tests |
| M5-05 | SMS provider | Bean behind registry + plan/cap gates | `DeliveryProviderRegistry.java:33-66`; M3 counters | delivery sms provider; plan cols V177 (sms) | Vendor HTTP adapter (env config); cap check in DeliveryService path |
| M5-06 | WhatsApp provider | Same seam, whatsapp bean | registry; SMS card output | whatsapp provider; V177 whatsapp col | Plan gate Enterprise default; template-message payload mapping |
| M5-07 | Push notifications | V179 device_tokens; FCM/APNs sender; tech registration | technician login/sign-out paths | backend push service; technician app token lifecycle | Register on login, unregister on sign-out, deep-link payload |
| M5-08 | Payment gateway go-live | Razorpay/Stripe behind M3 seam (Q79 founder pick first) | M3-08 seam; delivery webhook verify pattern | provider impl; webhook controller | Signature verify; idempotent event handling; SubscriptionService-only writes |
| M5-09 | SSO login flow build (fast-follow) + Q49 checkpoint | Browser OIDC flow + identity linking; record Q49 decision | M5-01 config; M1 select flow | auth sso endpoints; app deep-link handling; 00-decisions append | Discovery cache; state/nonce; linking rules §G; Q49 decision record |

Dependencies: M5-01 before M5-09; M5-02 before M5-03; M5-04 independent;
M5-05/06 after V177 plan cols (in M5-05 card); M5-08 after founder vendor pick (Q79).
**Explicitly not in M5:** billing rule changes (gateway card only plugs in),
branding (M4 done), SAML (only if a named enterprise prospect requires it — new decision).

## FOUNDER CHECKLIST APPENDED 2026-12-10 (do early — external lead times)

1. **Confirm plan-feature tiers** (§D V177 seeded defaults: SSO Enterprise;
   API keys Growth+; webhooks Growth+; SMS Growth+; WhatsApp Enterprise; push all) — founder confirm or adjust before M5-05/M5-02 build.
2. **UAE SMS sender-ID + WhatsApp Business approvals: start early** — regulatory/
   vendor approval lead times (sender ID registration, WhatsApp business verification
   and template approval) are weeks, not days. Blocks M5-05/M5-06 go-live, not their build.
3. **Payment gateway must support AED** — verify vendor UAE/AED support *before*
   choosing Razorpay vs Stripe (Q79): Razorpay is India-first (AED support to verify);
   Stripe supports AED via UAE entity/accounts (verify). No gateway card starts
   until vendor+AED confirmed.
4. **Create Apple APNs + Firebase credentials early** — Apple Developer account
   review + FCM project setup lead times block M5-07 device testing.
5. **Correction note (outbox):** the earlier discovery-phase claim "OutboxService
   exists" was **wrong** — `platform_outbox_events` (V100) has zero writers
   (grep-verified in M5 research). **Spot-check recommendation:** other
   sub-agent-derived claims in `logic-spec-backend.md` that were only
   spot-checked (not exhaustively re-read) should be re-verified before their
   module specs are implemented — specifically: per-endpoint route inventories
   beyond the spot-checked controllers, `TemplateScope` server-side query lines
   (marked UNCLEAR in spec), outbox-adjacent event claims (JOB_* notify/audit
   payloads), and scheduler claim/locking behaviour (none found ≠ none exists
   in workers' SQL — M6-05 reads each worker's claim query).
