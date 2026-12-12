Status: DRAFT, last updated 2026-12-10

# PROGRESS — live tracker (update at the end of EVERY session)

## Current focus

- **Next card:** M0-01 (env-only scripts) — after START-HERE pre-flight items 1–2 (founder checklist started).
- **Gate in progress:** M0 (see Milestones). No card starts before its dependencies are DONE.

## Cards

Status key: TODO / IN PROGRESS / BLOCKED / DONE. All start TODO (none completed yet).

| Card ID | Module | Title | Depends on | Status | Branch | Started | Closed | Verified by | Notes |
|---|---|---|---|---|---|---|---|---|---|
| M0-01 | M0 | Env-only scripts | — | TODO | | | | | |
| M0-02 | M0 | Secret rotation + history purge | M0-01 | TODO | | | | | Runbook R0–R6 in spec |
| M0-03 | M0 | Fail-fast prod config | M0-02 | TODO | | | | | NO TOTP guard (decision) |
| M0-04 | M0 | Protect prometheus | M0-03 | TODO | | | | | SecurityConfig:91 |
| M0-05 | M0 | Timezone persistence fix | — | TODO | | | | | |
| M0-06 | M0 | Forgot-password backend | — | TODO | | | | | V159 (see clash note) |
| M0-07 | M0 | Auth rate limiting (XFF fix) | M0-06 | TODO | | | | | E-03 |
| M0-08 | M0 | Client forgot + release guard + iOS plist | M0-01, M0-06, M0-07 | TODO | | | | | NO TOTP work |
| M0-09 | M0 | Hermetic CI | — | TODO | | | | | Gates M1 coding |
| M0-10 | M0 | Legacy freeze + flag honesty | M0-09 | TODO | | | | | Zero deletions |
| M1-01 | M1 | Platform guard + pure guards | M0-09 | TODO | | | | | P-G1 |
| M1-02 | M1 | Domain/session v2 | M1-01 | TODO | | | | | W-G2/W-G3/E-02 |
| M1-03 | M1 | JWT v2 + CurrentUser v2 + select endpoints | M1-02, M1-04 | TODO | | | | | V161 refresh cols |
| M1-04 | M1 | Org schema + backfill | M0-09 | TODO | | | | | V160–V164 proposed |
| M1-05 | M1 | Atomic org+branch+owner creation | M1-04 | TODO | | | | | P-G7/B-G8 |
| M1-06 | M1 | Tenant-keyed providers + switch protocol | M1-02 | TODO | | | | | W-G5/R-1 |
| M1-07 | M1 | Platform shell hoist + nav model | M1-01 | TODO | | | | | P-G3/P-G4 |
| M1-08 | M1 | Upload-limit alignment (decision #10) | — | TODO | | | | | Before pilot |
| M1-09 | M1 | Locale init + i18n fallback | — | TODO | | | | | T-G5/T-G6/P-G5 |
| M1-10 | M1 | Persist reference taxonomy | — | TODO | | | | | W-G8/P-G10 |
| M1-11 | M1 | Drift schema v2 (offline scoping) | — | TODO | | | | | T-G1 |
| JC-01 | M1 | Shared creation core + source column | M1-04 | TODO | | | | | V165 proposed |
| JC-02 | M1 | Technician create endpoint (+20/h limit, consent) | JC-01, M1-03 | TODO | | | | | Founder-confirmed |
| JC-03 | M1 | Self-service template list + opt-in | JC-01 | TODO | | | | | V166 proposed |
| JC-04 | M1 | Branch toggle + per-tech override | JC-01 | TODO | | | | | |
| JC-05 | M1 | Offline jobs replay | M1-11 | TODO | | | | | job_create op |
| JC-06 | M1 | Technician New Job screens | JC-02, JC-03, JC-04 | TODO | | | | | Prefetch templates |
| JC-07 | M2 | Admin visibility (badge + notify) | JC-01, M2-04 | TODO | | | | | Branch admins only |
| JC-08 | M3 | Meter/suspension enforcement for creates | JC-01, M3-02 | TODO | | | | | Folded into M3-02/M3-04 in M3 spec — see Notes |
| M2-01 | M2 | Platform sub-roles + matchers | M1-03 | TODO | | | | | B-G1/B-G3/B-G13 |
| M2-02 | M2 | Permissions + audit unification + vocabulary | M2-01 | TODO | | | | | B-G9/B-G10/X-G2 |
| M2-03 | M2 | Hybrid service splits | M2-02 | TODO | | | | | B-G4/W-G9 |
| M2-04 | M2 | Platform console completion + AdminApi split | M2-01, M2-03 | TODO | | | | | W-G6/P-G8 |
| M2-05 | M2 | Legacy retirement evidence + 410 | M2-03 | TODO | | | | | B-G5 |
| M3-01 | M3 | Plans + subscriptions schema/seed | M2-01 | TODO | | | | | Proposed AED tiers Q75 |
| M3-02 | M3 | Entitlement service + counters | M3-01, JC-01 | TODO | | | | | JC-08 core |
| M3-03 | M3 | Manual invoicing + VAT + PDF | M3-01 | TODO | | | | | V172 |
| M3-04 | M3 | Suspension enforcement sweep | M3-02 | TODO | | | | | Decision #9 |
| M3-05 | M3 | Dunning + rollover scheduler | M3-01 | TODO | | | | | Email only (no push) |
| M3-06 | M3 | Customer billing screens | M3-02 | TODO | | | | | View-only |
| M3-07 | M3 | Platform billing console | M3-03, M2-04 | TODO | | | | | |
| M3-08 | M3 | Gateway seam (manual provider) | M3-03 | TODO | | | | | Go-live = M5-08 |
| M4-01 | M4 | Brand schema + logo storage | M1-04 | TODO | | | | | V174 |
| M4-02 | M4 | Branding endpoints + contrast validation | M4-01 | TODO | | | | | Q81 logo serving |
| M4-03 | M4 | Runtime theming engine | M4-02 | TODO | | | | | Unbranded = zero diff |
| M4-04 | M4 | Subdomain resolution + web title/favicon | M4-03, M6-01 | TODO | | | | | Q86 infra first |
| M4-05 | M4 | PDF + public page + email branding | M4-01 | TODO | | | | | |
| M4-06 | M4 | Settings split org vs branch | M4-03 | TODO | | | | | W-G10 |
| M4-07 | M4 | Client brand sweep + goldens | M4-03, M4-05, M4-06 | TODO | | | | | E-01/R-6 |
| M5-01 | M5 | SSO schema + platform config | M1-03 | TODO | | | | | Design now |
| M5-02 | M5 | API keys backend | M1-03 | TODO | | | | | |
| M5-03 | M5 | API keys + webhooks admin UI | M5-02 | TODO | | | | | Workshop settings |
| M5-04 | M5 | Outbound webhooks + outbox writers | M1 | TODO | | | | | Builds outbox (new) |
| M5-05 | M5 | SMS provider | M3-01 | TODO | | | | | Sender-ID approval early |
| M5-06 | M5 | WhatsApp provider | M5-05 | TODO | | | | | Business approval early |
| M5-07 | M5 | Push notifications | M1 | TODO | | | | | APNs/FCM creds early |
| M5-08 | M5 | Payment gateway go-live | M3-03 | TODO | | | | | Founder picks vendor (Q79) |
| M5-09 | M5 | SSO login build (fast-follow) + Q49 checkpoint | M5-01 | TODO | | | | | May trail M6 |
| M6-01 | M6 | Reverse proxy + wildcard DNS/TLS | — | TODO | | | | | Q86; gates M4-04 |
| M6-02 | M6 | Automated encrypted backups + restore drill | — | TODO | | | | | Q90 target needed |
| M6-03 | M6 | Staging environment | — | TODO | | | | | |
| M6-04 | M6 | Image pipeline + deploy promotion | M6-03 | TODO | | | | | |
| M6-05 | M6 | Worker leases | — | TODO | | | | | B-G6 |
| M6-06 | M6 | Externalised rate limits (2nd instance) | M6-05 | TODO | | | | | Trigger-gated |
| M6-07 | M6 | Dashboards + alerting | M0-04 | TODO | | | | | Prometheus exists |
| M6-08 | M6 | Error tracking + logs + uptime | M6-07 | TODO | | | | | Q91 choice |
| M6-09 | M6 | Retention defaults + export/delete | M1-04 | TODO | | | | | V180; legal confirm Q92 |
| M6-10 | M6 | Legacy drops after evidence | M2-05 | TODO | | | | | V181 gated |
| M6-11 | M6 | Pen-test readiness pack | M2-02 | TODO | | | | | Pre-pilot |
| M6-12 | M6 | Storage growth + sizing review (quarterly) | M6-07 | TODO | | | | | Recurring |
| M7-01 | M7 | Signup backend (verify + atomic provision) | M1-05, M3-01 | TODO | | | | | V182 proposed |
| M7-02 | M7 | Abuse controls | M7-01 | TODO | | | | | Q95 captcha default off |
| M7-03 | M7 | Onboarding wizard | M7-01, M4-06 | TODO | | | | | |
| M7-04 | M7 | Demo org + weekly refresh | M3-01 | TODO | | | | | Q96 is_demo |
| M7-05 | M7 | Marketing site + pricing page | M3-01, M6-01 | TODO | | | | | Q97 apex domain |
| M7-06 | M7 | Legal + help centre pages | M6-11 | TODO | | | | | Content: founder/legal |
| M7-07 | M7 | Support process + in-app contact | M3-06 | TODO | | | | | Q98 mailbox |
| M7-08 | M7 | Activation metrics + pilot gate | M7-01..M7-07 | TODO | | | | | Exit: GO-LIVE-GATE |

## Blocked / waiting on founder

| Card(s) | Waiting on | Since | Notes |
|---|---|---|---|
| M0-02 | Q01 row-count verification (founder/dev) | — | No-prod-data assumed; verify before rotation |
| M5-08 | Q79 gateway vendor pick (AED support verified) | — | Seam (M3-08) unblocked meanwhile |
| M4-04 | M6-01 wildcard DNS/TLS (Q86) | — | Infra, not code |
| M6-02 | Q90 off-host backup target + key custody | — | Founder/ops |
| M7-05 | Q97 apex domain name | — | Founder |
| All M1+ | M0 preconditions 1–3 | — | START-HERE §1 |

## Decisions log

Pointer only — decisions live in `00-decisions.md` (append-only; never edit history there).
Latest: NO 2FA (2026-12-10), suspension semantics #9, upload limits #10,
technician-creates-jobs + founder confirmations (2026-12-10).

## Milestones (exit criteria copied from modules)

| Gate | Exit criteria (summary) | Evidence required |
|---|---|---|
| **M0 gate** | Secrets env-only + rotated/purged; CI hermetic green (all suites); prod guard fails on placeholders; prometheus locked; timezone persists; forgot-password + rate limit live; zero legacy deletions | M0 §N checklist + CI run links |
| **M1 gate** | Org model live (backfill reviewed); JWT v2 dual-accept; select flow + switch protocol proven; platform guard on; JC-01..06 technician creates online+offline; Drift v2 live | M1 §N + isolation tests |
| **Pilot gate** | M2 authz matrix green; M3 suspension matrix + first real invoice issued; M6-01 TLS + M6-02 restore drill ≤4h; pen-test pack done (M6-11); upload-limit pre-pilot verification (decision #10) | GO-LIVE-GATE pilot section signed by founder |
| **Go-live gate** | All M0–M7 acceptance criteria; pricing page live from DB plans; legal pages published; support mailbox monitored; funnel metrics flowing | GO-LIVE-GATE.md fully checked with evidence |

## Session log

| Date | Card | Outcome | Notes |
|---|---|---|---|
| 2026-12-10 | (plan created) | Operating system written; no code cards started | Next: START-HERE founder checklist + M0-01 |
