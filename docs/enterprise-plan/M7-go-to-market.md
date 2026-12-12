Status: DRAFT, last updated 2026-12-10

# MODULE M7 — Go-To-Market Readiness: Self-Signup, Onboarding, Demo, Marketing Site, Legal, Support, Launch Gate

Preconditions: M1 (atomic org creation), M3 (trial/subscription lifecycle),
M4 (brand fields for wizard's optional step), M5-01 (SSO config exists for
enterprise path in onboarding), M6-01/M6-02 (proxy/TLS + backups before public signup).
**M7 must not change billing rules (M3)** — signup consumes M3 trial mechanics as-is.

## A. Current state (verified)

- **No self-signup exists.** Organisations/branches are created only by platform
  admin (`POST /platform/workshops` today; M1 atomic `POST /platform/organisations`
  replaces shape). No public register endpoint (grep: no signup routes).
- **No email verification flow anywhere.** `Invitation` entity is dead code
  (no service/controller); account creation sets temporary passwords admin-side
  (platform workshop form flow, Part 2c). Password reset exists only from M0.
- **No marketing/pricing/legal/help pages.** Web presence = the three app shells
  on their own hosts; no landing page, no public plans endpoint.
- **No support channel in-product:** no support mailbox routing, no in-app contact
  (sign-in screens reference workshop admin only, per earlier audits).
- **Demo data:** dev seeders exist (`dev/` module, demo initializer checks platform
  admin — `DevDataInitializer.java:70` from earlier grep) but produce dev fixtures,
  not a sales demo org.
- Trial mechanics, billing meters and upgrade prompts are M3-owned (assumed).

## B. Gap list

| Kind | Items |
|---|---|
| Missing | Public signup + email verification; abuse controls; onboarding wizard; demo org refresh; marketing/pricing site; legal pages; help centre; support process; activation metrics |
| Partial | Atomic org creation exists (M1-05) but platform-only; SMTP sending exists (delivery provider) without a generic mail service (M3-05 adds one — reuse it) |
| Needs refactor | None — M7 is additive surface over M1/M3/M4 mechanics |
| Keep as is | Platform-created orgs (concierge path stays for pilots); manual invoicing |

## C. Target design

Public funnel: landing/pricing site (separate tiny static front-end, **net-new** —
`marketing/` folder proposed, served by the M6 reverse proxy on apex host) →
**Sign up** (workshop name, owner email, password, country=UAE default) →
email verification (token link, 24h) → atomic provision (org + first branch +
ORG_OWNER + TRIALING Starter subscription, M1-05 + M3-01 hooks) → onboarding
wizard in workshop_admin_app (branch details → invite team → pick self-service
templates → optional brand → first job CTA) → trial lifecycle per M3.
Abuse control is layered: email verification (primary), IP+email rate limits,
disposable-domain blocklist (config list), optional captcha env-gated (default off
until abuse observed — founder Q95). Demo org: synthetic, clearly labelled,
excluded from meters/metrics, refreshed weekly by script.

## D. Data model (Flyway V182+ only if needed; renumber by merge order)

| Version | Change | Spec |
|---|---|---|
| V182 | `signup_email_verifications` | `id BINARY(16) PK`, `email_normalized VARCHAR(320) NN` (no user FK yet — pre-account), `token_hash BINARY(32) NN UNIQUE`, `expires_at`, `consumed_at NULL`, `created_at`, index `(email_normalized)`; mirrors M0 reset-token pattern |
| V182 | `signup_attempts` (abuse counters, optional) | `id, ip_hash BINARY(32), email_hash BINARY(32), attempted_at` — or compute from logs; table only if M7-02 chooses DB-backed limits over in-memory (default: in-memory + logs, no table) |
| — | Activation events | Reuse audit writer (M2) with `SIGNUP_*`/`ONBOARDING_*` action codes — no new table |

## E. Backend design

- `SignupService`: `requestVerification(email, ip)` (rate-limited, neutral response,
  sends mail via M3 MailService), `verify(token)`, `completeSignup(token, orgName, branchName,
  ownerName, password)` → single tx: create user (policy per M0), org+branch+owner (M1-05 core),
  TRIALING subscription (M3-01 hook), audit `SIGNUP_COMPLETED`. Idempotent by verification token.
- Abuse: per-IP 5/hour + per-email 3/day (env `SIGNUP_RATE_*`, defaults in card);
  disposable-domain blocklist from config list (env/file — founder maintains);
  captcha env-gated (`SIGNUP_CAPTCHA_SECRET` name-only, default unset = off).
- `PublicPlansController`: `GET /public/plans` permitAll → active plans (prices excl. VAT +
  `vatRateBps` field so site can show "+5% VAT" honestly).
- `DemoOrgService`/refresh script: weekly job recreates demo org data set
  (org flagged `is_demo` via metadata in audit payload — **no schema flag in v1**;
  demo org identified by reserved slug `demo` + excluded from meters by slug check in M3 counters — cleaner: add `organisations.is_demo BOOLEAN` in V182, default FALSE; founder confirm in card review).
- Metrics: activation funnel events as audit actions (SIGNUP_VERIFIED, ONBOARDING_COMPLETED,
  FIRST_JOB_CREATED, FIRST_TEAM_INVITE, TRIAL_STARTED, TRIAL_CONVERTED) queryable for pilot reporting.

## F. API contract

| Endpoint | Auth | Notes |
|---|---|---|
| `POST /api/v1/public/signup/request-verification` | public, rate-limited | `{email}` → neutral 202 always |
| `POST /api/v1/public/signup/verify` | public (token) | `{token}` → short-lived completion credential |
| `POST /api/v1/public/signup/complete` | public (credential) | `{orgName, branchName, ownerName, password}` → 201 + session (auto-login as ORG_OWNER) |
| `GET /api/v1/public/plans` | public | active plans w/ allowances + vatRateBps |

## G. Business rules (testable)

1. No org exists before email verification (attempts create nothing but verification rows).
2. One trial per email+org: repeat signup with consumed email → neutral "check your inbox" (no enumeration), no second trial.
3. Trial = Starter allowances 14 days (M3), then M3 suspension unless plan+invoice (founder-confirmed G.4 rule).
4. Wizard is skippable at every step; dashboard shows completion checklist until done.
5. Demo org: slug `demo`, data labelled in UI (banner), excluded from billing meters and platform usage aggregates.
6. Pricing page prices = DB plan rows (never hard-coded in marketing site); "+ VAT" labelling per UAE rules.
7. Support mailbox: `support@` (domain TBD by founder) monitored with 1-business-day response target published on help centre (aspirational SLA, labelled as such).

## H. Background jobs / events / schedulers

- Demo refresh weekly (script/scheduler, §E).
- Verification-token purge with retention sweep (M6-09 patterns).
- Funnel events via audit writer (§E) — no new scheduler.

## I. Client work per app

| Surface | Work |
|---|---|
| marketing/ (net-new static site) | Landing (value prop for UAE workshops, screenshots from golden/demo org), pricing page fed by `/public/plans` (AED, excl. VAT note), legal routes, help centre links, signup CTA → workshop app signup route on apex host |
| workshop_admin_app | Signup pages (request/verify/complete) + onboarding wizard (4 steps §C, skippable, resumable), first-run checklist on Overview, in-app upgrade prompts ("contact sales" mailto + plan compare read-only) at M3 limit errors, support link in settings |
| platform_admin | Demo-org badge + refresh action; signup-attempt/abuse log view (counts only); activation funnel mini-dashboard (counts from audit events) |
| technician | None (demo banner n/a; techs join via invites as today) |

## J. Security and tenancy

Signup endpoints are public: rate limits (§E), neutral responses, tokens hashed
+ single-use + 24h expiry, passwords policy-enforced server-side, verification
required before any tenant row exists. Provisioning reuses M1 atomic path
(token-scoped org from created row only — nothing client-supplied is trusted
beyond names/email). Demo org credentials are public-by-design (labelled, no real
data, reset weekly) — never reuse demo creds patterns elsewhere.

## K. Observability

Counters: `signup.requests{result}`, `signup.verified`, `signup.completed`,
`onboarding.completed`, funnel conversion queryable via audit (§E). Alert: signup
error-rate spike / verification mail failures (SMTP health).

## L. Tests

- Signup E2E (staging): request→verify (fake SMTP)→complete→owner session, wizard
  skips work, trial limits enforced by M3 checks.
- Abuse: rate-limit boundaries per IP/email; disposable domain rejected; consumed
  token reuse rejected; repeat-trial attempt neutral.
- Isolation: signup org A data invisible to org B (inherited M1 tests + signup fixture).
- Pricing page: renders DB plan prices (change plan price in test DB → page reflects), VAT note present.
- Demo refresh: run twice → identical counts, no orphan rows, meters zero.

## M. Rollout

Order: M7-01 backend → M7-02 abuse polish → M7-03 wizard → M7-04 demo → M7-05 site →
M7-06 legal/help content (founder/legal supplied) → M7-07 support process live →
M7-08 pilot gate. Public signup stays **disabled by config** until pilot gate:
`SIGNUP_ENABLED` env gate on public endpoints (platform-created orgs unaffected).

## N. Acceptance criteria

☐ Stranger can sign up → verify → trial org → wizard → first job, zero staff touch ☐ Abuse controls proven (limits/disposable/neutral responses) ☐ Pricing page mirrors DB plans with VAT labelling ☐ Legal pages live with version dates; DPA + subprocessor list published ☐ Demo org present, labelled, refreshed, meter-exempt ☐ Support mailbox monitored; first-response target published ☐ Funnel metrics queryable (signup→trial→paid) ☐ Pilot gate checklist (Part 5 §4 preconditions + M6-01/02) signed

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M7-01 | Signup backend (verify + atomic provision) | V182 tokens; SignupService (§E) | M1-05 atomic create; M0 reset-token pattern; M3 trial hook | identity/public signup module | Neutral request, hashed tokens, single-tx provision+TRIALING, auto-login response |
| M7-02 | Abuse controls | Rate limits, disposable blocklist, optional captcha (§E) | M0-07 limiter pattern | signup endpoints hardening | IP/email limits env-tuned; blocklist config; neutral/error parity tests |
| M7-03 | Onboarding wizard (workshop app) | 4-step skippable wizard + checklist (§I) | workshop settings/shell; M1 select flow | workshop features/onboarding | Steps §C; resumable state server-side (audit markers); goldens |
| M7-04 | Demo org + weekly refresh | Labelled demo tenant, meter-exempt (§E) | seeders; M3 counters | demo service/script; V182 is_demo col | Synthetic jobs/templates; refresh job; banner in workshop app for demo slug |
| M7-05 | Marketing site + pricing page | Net-new static site; plans from API (§I) | M3 plans; brand basics (M4 default look) | `marketing/` static app; `/public/plans` endpoint | Landing+pricing+signup CTA; AED excl-VAT labelling; proxy routing (apex host) |
| M7-06 | Legal + help centre pages | Terms/privacy/DPA/subprocessors/help routes (content founder-supplied) | M6-11 pack; PDPL notes | marketing routes | Version-stamped pages; subprocessor list; help articles seed |
| M7-07 | Support process + in-app contact | support@ routing, settings support card, upgrade/contact-sales prompts | workshop settings | mail routing (ops) + app links | Mailbox monitored; prompts wired to M3 limit errors |
| M7-08 | Activation metrics + pilot gate | Funnel from audit events; pilot checklist (§N) | audit writer (M2) | platform funnel view; runbook doc | Count queries; gate checklist signed by founder |

Dependencies: M7-01 after M1-05+M3-01; M7-03 after M4 settings patterns;
M7-05 after M6-01 proxy (apex host); M7-08 last (gate).
**Explicitly not in M7:** billing rule changes (M3), branding engine (M4), SSO (M5-09).

## P. Consolidated master build order (M0–M7) + estimate (2 devs + part-time QA)

```
M0 Stabilize/secure (M0-01..M0-10)                      ~3–4 wks   [hard prerequisite]
  └─ M6-01 proxy/TLS + M6-02 backups (parallel, ops)    ~1–2 wks (spread)
M1 Org/JWT v2/offline v2 + JC-01..JC-06                 ~8–10 wks
M2 Permissions/sub-roles/console/hybrids/audit/vocab    ~5–6 wks   (+ JC-07 2d)
M3 Billing (plans/meters/invoicing/dunning)             ~6–8 wks   (+ JC-08 2d)
M4 White-label (needs M6-01 for M4-04)                  ~5–6 wks
M5 Enterprise (keys/webhooks/providers/gateway/SSO)     ~7–9 wks   (SSO build fast-follow +2)
M6 Scale/ops (staging/pipeline/observability/PDPL)      ~4–6 wks spread across program
M7 GTM (signup/wizard/demo/site/legal/pilot gate)       ~4–6 wks
────────────────────────────────────────────────────────────────────
Total engineering: ~42–55 dev-weeks of card work.
Calendar with 2 devs + part-time QA (parallelizable pairs noted):
  Critical path M0 → M1 → M2 → M3 → M7 ≈ 5–7 months elapsed;
  M4/M5/M6 interleave on the second dev track.
```

Hard ordering constraints: M0-09 before M1 client work; M1-03/04 before M1-05/06;
M2-01 before M3 endpoints; M3-02 before M7-08 pilot; M6-01 before M4-04;
M6-02 before pilot data; M4-03 before M4-06/07; M5-04 before M5-03 UI; JC-05 after M1-11.
External lead times (start early, not on critical path): SMS sender-ID/WhatsApp
approvals (M5), APNs/FCM credentials (M5), accountant VAT review (pre-launch),
pen-test scheduling (M6-11, pre-pilot).
