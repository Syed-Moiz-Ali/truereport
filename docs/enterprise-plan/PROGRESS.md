Status: DRAFT, last updated 2026-12-15

# PROGRESS — live tracker (update at the end of EVERY session)

## Current focus

- **Next card:** M0-08 (client forgot + release guard + iOS plist) — M0-07 DONE 2026-12-15 (branch `feat/m0-07-auth-rate-limit`); its dependencies M0-06/M0-07 are DONE.
- **Gate in progress:** M0 (see Milestones). No card starts before its
  dependencies are DONE. M0-09 is PARTIAL and M0-10 is SCOPE CHANGE NEEDED
  (see Cards) — M1 implementation stays gated until both are resolved.
- **Migration numbering (2026-12-15):** repo max is
  `V160__password_reset_tokens.sql` (M0-06); next free is **V161**. Every
  V159–V182 number proposed in the module specs (and in Notes cells below,
  e.g. M0-06 "V159", M1-04 "V160–V164 proposed") is a *proposal* that must
  be renumbered from the repo's actual max at implementation start
  (AGENT-PLAYBOOK §c) — never edited into an applied migration.

## Cards

Status key: TODO / IN PROGRESS / BLOCKED / DONE / PARTIAL / SCOPE CHANGE NEEDED.
As of 2026-12-15: M0-01 DONE, M0-02 DONE (rotation, purge excepted), M0-03
DONE, M0-04 DONE, M0-05 DONE, M0-06 DONE, M0-07 DONE, M0-09 PARTIAL, M0-10 SCOPE CHANGE NEEDED; all other cards TODO.

| Card ID | Module | Title | Depends on | Status | Branch | Started | Closed | Verified by | Notes |
|---|---|---|---|---|---|---|---|---|---|
| M0-01 | M0 | Env-only scripts | — | DONE | main (`1956a20d`) | 2026-12-13 | 2026-12-13 | `1956a20d` (FIX.1, A-FF-10); `docs/releases/2026-12-ui-rebuild.md` FIX.1 | Launchers/QA scripts load gitignored `server/.env.local` and fail loudly when absent; no fallback literals (`run-backend.ps1`, `tools/qa/api_up.ps1`, `tools/qa/api_test_env.ps1`) |
| M0-02 | M0 | Secret rotation + history purge | M0-01 | DONE (rotation) — purge deferred (exception) | main (`1956a20d`) | 2026-12-13 | 2026-12-13 | `1956a20d` (FIX.1); key-ring decrypt pinned by `SecretCipherTest` | **Exception:** rotation DONE (DB/JWT/encryption rotated, old values dead, sessions invalidated; previous keys decrypt legacy rows via key ring). History purge DEFERRED — old values remain in git history, revoked. Decision + condition in `00-decisions.md` (2026-12-15): purge before the repo is made public or shared outside the team. Runbook R0–R6 in spec stands for that later purge |
| M0-03 | M0 | Fail-fast prod config | M0-02 | DONE | `feat/m0-03-fail-fast-prod-config` | 2026-12-15 | 2026-12-15 | `ProductionSafetyGuardTest` 6/6 (2 new); `mvn -B test` 596 run / 0 failures / 4 skipped + JaCoCo met; `npm run gate` PASS (0 findings); prod boot proof: placeholder `DELIVERY_WEBHOOK_SECRET` → `Unsafe production configuration: DELIVERY_WEBHOOK_SECRET must be set…` (`ProductionSafetyGuard.java:42`), valid value → `Started TrueReportApplication in 10.775 seconds`, guard trips 0 | Guard `require()` for webhook secret runs FIRST in prod. Placeholder rule: normalised (trim/lower/`_`→`-`) value containing change-me/changeme/secret/test/local/dev/example/placeholder/your- (or blank) is rejected — fail-closed substring match, rationale in code. Literal default `change-me-local-only` removed from `DeliveryWebhookService` (@Value now no-default) and `application.yml:137` (now `${DELIVERY_WEBHOOK_SECRET:}` empty; prod-closed by guard — full no-default would break dev/CI tests with no env var set, outside card cage). Compose forwards `DELIVERY_WEBHOOK_SECRET` with `${…:?}` plus spec §D names (PII keys, SMTP_*, RETENTION_*, EVIDENCE_ALLOW_FILE_SOURCE); both `.env.example` files document them. NO new guard requires for JWT/encryption/DB password — already enforced (yml no-defaults + `SecurityConfig` ≥32B base64 + `SecretCipher`/`PiiCipher` parsing). NO TOTP check (NO-2FA decision; spec §E:58/§L:131 totp text superseded at spec:239). Spec discrepancy: "no guard test exists" (spec:198) was stale — `ProductionSafetyGuardTest` existed (FULLTEST F2) and was extended |
| M0-04 | M0 | Protect prometheus | M0-03 | DONE | `feat/m0-04-protect-prometheus` | 2026-12-15 | 2026-12-15 | `ActuatorPrometheusSecurityTest` 1/1 (red-first: unauth was 200); `mvn -B test` 597 run / 0 failures / 4 skipped + JaCoCo met; `npm run gate` PASS (0 findings); live boot of new jar (dev, :18099): `GET /actuator/prometheus` unauth → `HTTP/1.1 401`, `GET /actuator/health` unauth → `HTTP/1.1 200` | Removed `/actuator/prometheus` from permitAll (`SecurityConfig.java:91`); explicit `hasRole("PLATFORM_ADMIN")` matcher at `:94`. Exact pinned statuses (SecurityProblemWriter): unauth 401, WORKSHOP_ADMIN/TECHNICIAN 403, PLATFORM_ADMIN 200, health 200 public. `/actuator/info` deliberately unchanged (was any-authenticated-role via `anyRequest()` at `:101`, remains so). `/v3/api-docs/**` + swagger untouched; `application.yml` untouched (endpoint stays enabled, only protected; management.health.mail disabled in test props mirroring run-backend.ps1 so health isn't 503 from MailHealthIndicator). No B3 row exists in issue-register (grep-verified) — nothing to close; E-03 is M0-07 XFF, untouched. M0-03 residual recorded as new issue E-05 (blank webhook secret rejection) |
| M0-05 | M0 | Timezone persistence fix | — | DONE | `feat/m0-05-timezone-fix` | 2026-12-15 | 2026-12-15 | `WorkshopTimezoneIntegrationTest` 3/3 (red-first: invalid zone was 201, catalog 404, DTO field missing); `mvn -B test` 600 run / 0 failures / 4 skipped + JaCoCo met; Flutter ×3: technician 501, workshop 335, platform 446 all passed; `flutter analyze --fatal-infos` clean (app + workspace); `npm run gate` PASS (0 findings); goldens regen only `workshop_new_390/1440` + `workshop_edit_1440`, visually reviewed (create defaults Asia/Dubai, edit pre-selects Asia/Riyadh); live jar proof (dev :18099): create Europe/Berlin → read back `timezone=Europe/Berlin`, invalid zone → 400, catalog 604 zones incl. Europe/Berlin + Asia/Dubai, cleanup deactivated | Backend: `Workshop.setTimezone` (after setBranchName); `PlatformWorkshopService` validates via `ZoneId.of` BEFORE any mutation (create omitted→Asia/Dubai entity default; update omitted→keep; invalid→400 `WORKSHOP_TIMEZONE_INVALID` + FieldIssue, no partial persist — name-change-riding-along tested), stale comment deleted; `timezone` added (appended, additive) to all three DTOs (`tenancy/api/WorkshopDto`, `localization/api/WorkshopDtos`, `HierarchyWorkshopDto`) + 3 toDto sites. **intl discrepancy resolved in-card:** package:intl 0.20.3 exposes no zone list (pub-cache grep empty), so served catalog `GET /api/v1/platform/timezones` (PLATFORM_ADMIN, sorted `ZoneId` ids) added instead of a hardcoded client list. Client: `PtDropdown` in pt_primitives mirroring PtField; `timezonesProvider`; HierarchyWorkshop.timezone (default Asia/Dubai); register/update always send the selected zone; catalog failure falls back to [selected]. Key `field.workshop.timezone` in en/ar/es/fr + COPY.md + generated constant hand-inserted in committed style (full regen churns ~1,600 lines from SDK formatter drift — parity by name, suites green). Workshop-admin read-only display DEFERRED: settings surface exists (`workshop_settings_page.dart:16`) but session Membership carries no timezone and the app has no workshop-detail fetch — plumbing deferred, no new screen. R-5 (M1 backfill/no-CHECK) untouched by design. Note: this env's Dart formatter rewrote edited files wholesale; affected files were restored to HEAD and edits re-applied byte-preserving (final diff surgical) |
| M0-06 | M0 | Forgot-password backend | — | DONE | `feat/m0-06-forgot-password-backend` | 2026-12-15 | 2026-12-15 | `PasswordResetIntegrationTest` 5/5 (red-first: endpoints 404); `mvn -B test` 605 run / 0 failures / 4 skipped + JaCoCo met; `npm run gate` PASS (0 findings); live jar proof (dev :18099): request unknown email → 202, bogus reset token → 400 (code asserted in integration test body) | **Migration renumbered:** spec's V159 taken (`V159__german_language_to_setup.sql`) → implemented as **V160__password_reset_tokens.sql** (repo max+1 verified numerically). Table mirrors refresh_tokens: BINARY(16) id/user_id FK, token_hash BINARY(32) UNIQUE, expires/consumed/created DATETIME(6), ip_hash. Token: 32 SecureRandom bytes, base64url-no-padding (mirrors AuthService.randomToken), only SHA-256 hash stored. Request: ACTIVE-only eligibility, prior live tokens stamped consumed (max 1 live), mail link `{PUBLIC_BASE_URL}/reset-password?token=…` (path M0-08 must serve), always 202 `{}`. Reset: consumed→400 `PASSWORD_RESET_TOKEN_USED`, unknown/expired→400 `PASSWORD_RESET_TOKEN_INVALID`, policy via existing PasswordPolicy (422 `PASSWORD_POLICY_VIOLATION` — spec §F's "400 policy" superseded by existing pattern; token stays live after policy failure), all refresh sessions revoked (old access token 401s via CurrentUserService session check), audit `PASSWORD_RESET_REQUESTED/COMPLETED/FAILED` via recordAuth (no email/token anywhere), counter `truereport.auth.password_reset{outcome}`. `purgeExpired()` method only (7-day retention), no scheduler. DTOs named ForgotPasswordRequest/ResetPasswordRequest (PasswordResetRequest name already taken by admin-set DTO). No register row existed for forgot-password — nothing to close; open-questions Q16 note untouched (M0-07 still locates its filter tests) |
| M0-07 | M0 | Auth rate limiting (XFF fix) | M0-06 | DONE | `feat/m0-07-auth-rate-limit` | 2026-12-15 | 2026-12-15 | `AuthRateLimitFilterTest` 8/8 + `ClientIpResolverTest` 3/3 (deterministic injected clock; red-first: classes missing, hop formula off-by-one found by test); `AuthRateLimitIntegrationTest` 1/1 (real chain, lowered budgets: login 429 envelope + Retry-After, password/request 202s preserved then 429, health 200); `mvn -B test` 617 run / 0 failures / 4 skipped + JaCoCo met; `npm run gate` PASS (0 findings); live jar hammer (dev, prod defaults): 30 logins → 30×401, 31st → 429 with Retry-After=599, health 200 | AuthRateLimitFilter (OncePerRequest, addFilterBefore BearerToken): POST login 30, password/request 5, password/reset 10, refresh 60, 2fa/** 10 per 10min per (bucket,IP), sliding deque mirroring PublicReportRateLimitFilter, bounded 10k keys w/ expired eviction, injectable Clock bean. 429 via SecurityProblemWriter.commenceRateLimited (same ProblemDetail envelope, code RATE_LIMITED, messageKey error.rateLimited, Retry-After header). Shared ClientIpResolver (remoteAddr default; XFF only at truereport.security.trusted-proxy-hops, env TRUSTED_PROXY_HOPS, client entry = entries[size-hops]) now used by BOTH filters — E-03 closed. Counter truereport.auth.rate_limited{path=bucket}; audit AUTH_RATE_LIMITED with ipHash-only metadata (raw IP never logged). Tunables truereport.auth.rate-limit.* (env AUTH_RATE_LIMIT_*). Test-suite fallout handled in-card: shared-context suites legitimately exceed 30 logins/10min and HttpClient5 auto-retries 429s after Retry-After (~600s stalls — AuthTotpCoverageTest) → test-only budgets raised via server/src/test/resources/application.properties (production defaults unchanged; rate-limit integration test overrides back down). M0-06 semantics unchanged (429 is the only new response, scoped POSTs only) |
| M0-08 | M0 | Client forgot + release guard + iOS plist | M0-01, M0-06, M0-07 | TODO | | | | | NO TOTP work |
| M0-09 | M0 | Hermetic CI | — | PARTIAL | main (`.github/workflows/ci.yml`, `nightly.yml`) | | | CI + `docs/qa/fulltest/CERTIFICATE.md` (S1–S13, 2026-12-14) | Gates M1 coding. **Done:** CI MySQL 8.4 service + `mvn -B test` with ephemeral per-run secrets; all three Flutter suites in CI (`flutter test --coverage` per app); coverage (Flutter coverage gate + JaCoCo summary/upload, floors in `server/pom.xml` / `tools/ci/flutter_coverage_gate.py`); golden reproducibility (Windows `--update-goldens` shots + `git diff --exit-code`); repo gates (`npm run gate` in CI); contrast gate (`tools/ci/contrast_gate.py`); nightly `integration-edges` job added (`nightly.yml`, `7f2f757a`; not yet run on CI per CERTIFICATE S7). **Still missing per card:** Testcontainers MySQL (CI uses a service container; no Testcontainers in `server/pom.xml`); Flyway Java-discovery proof; placeholder-secret guard tests; `mvn verify` (CI runs `mvn -B -DskipTests package` + `mvn -B test`, not verify) |
| M0-10 | M0 | Legacy freeze + flag honesty | M0-09 | SCOPE CHANGE NEEDED | | | | | **Stop-and-ask — do not execute as written:** the 2026-12 UI rebuild (`4032c067`, `docs/releases/2026-12-ui-rebuild.md`) deleted/replaced the legacy screens this card was written to freeze (card's zero-deletions premise no longer holds). Card must be rewritten (or closed) by founder/architect before anyone executes it; this sync adds only this pointer and does not rewrite the module spec |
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
| M6-11 | M6 | Pen-test readiness pack | M2-02 | TODO | | | | | Pre-pilot. Input pack exists: audit/fix trail at `docs/qa/audit-2026-12/` (EXECUTIVE + audit2 FIX.1–FIX.4 verifies) and `docs/qa/fulltest/` (CERTIFICATE S1–S13 + evidence) — link as the input pack, do not re-create |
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
| M0-02 (purge only) | History purge before repo is made public or shared outside the team (founder decision 2026-12-15, `00-decisions.md`) | 2026-12-15 | Rotation DONE (`1956a20d`); purge deferred exception — old secret values remain in git history, revoked/dead. Q01 row-count re-verification still stands at implementation start (decision #1) |
| M5-08 | Q79 gateway vendor pick (AED support verified) | — | Seam (M3-08) unblocked meanwhile |
| M4-04 | M6-01 wildcard DNS/TLS (Q86) | — | Infra, not code |
| M6-02 | Q90 off-host backup target + key custody | — | Founder/ops |
| M7-05 | Q97 apex domain name | — | Founder |
| All M1+ | M0 preconditions 1–3 (START-HERE §1) | — | Precondition 1 DONE-with-exception (purge deferred); M0-09 PARTIAL and M0-10 SCOPE CHANGE NEEDED still gate M1 coding |

## Decisions log

Pointer only — decisions live in `00-decisions.md` (append-only; never edit history there).
Latest: history-purge deferral (2026-12-15, M0-02 exception), NO 2FA
(2026-12-10), suspension semantics #9, upload limits #10,
technician-creates-jobs + founder confirmations (2026-12-10).

## Milestones (exit criteria copied from modules)

| Gate | Exit criteria (summary) | Evidence required |
|---|---|---|
| **M0 gate** | Secrets env-only + rotated (history purge deferred per 2026-12-15 exception — purge before public/external share); CI hermetic green (all suites); prod guard fails on placeholders; prometheus locked; timezone persists; forgot-password + rate limit live; zero legacy deletions | M0 §N checklist + CI run links |
| **M1 gate** | Org model live (backfill reviewed); JWT v2 dual-accept; select flow + switch protocol proven; platform guard on; JC-01..06 technician creates online+offline; Drift v2 live | M1 §N + isolation tests |
| **Pilot gate** | M2 authz matrix green; M3 suspension matrix + first real invoice issued; M6-01 TLS + M6-02 restore drill ≤4h; pen-test pack done (M6-11); upload-limit pre-pilot verification (decision #10) | GO-LIVE-GATE pilot section signed by founder |
| **Go-live gate** | All M0–M7 acceptance criteria; pricing page live from DB plans; legal pages published; support mailbox monitored; funnel metrics flowing | GO-LIVE-GATE.md fully checked with evidence |

## Session log

| Date | Card | Outcome | Notes |
|---|---|---|---|
| 2026-12-10 | (plan created) | Operating system written; no code cards started | Next: START-HERE founder checklist + M0-01 |
| 2026-12-15 | M0-SYNC | Plan reconciled with shipped state (branch `feat/m0-plan-sync-reconcile`); docs only, no code | Created root `CLAUDE.md` (<150 lines); PROGRESS: M0-01 DONE (`1956a20d`), M0-02 DONE (rotation) with purge-deferred exception + `00-decisions.md` entry, M0-09 PARTIAL (done vs missing listed), M0-10 SCOPE CHANGE NEEDED (stop-and-ask pointer only), M6-11 input pack linked; migration note (max V159, next V160, proposals renumber); README M1–M7 status → "specced". No tests run (docs only). Next card: M0-03 |
| 2026-12-15 | M0-SYNC (housekeeping) | Git lag fixed + START-HERE folded in, then ff-merged | Pushed 5 lagged `main` commits (`d5375f0d..7f2f757a`); START-HERE: CLAUDE.md checkbox ticked, precondition 1 annotated with 2026-12-15 purge deferral, §4 script M0-01→M0-03 (commit `2be4ac3a`); `git merge --ff-only feat/m0-plan-sync-reconcile` to `main`, pushed (`2be4ac3a`). README dated appendices + per-card Notes numbers left alone per instruction |
| 2026-12-15 | M0-03 | DONE — fail-fast prod config (branch `feat/m0-03-fail-fast-prod-config`) | Guard webhook-secret require (placeholder rule in code comment); literal webhook default removed (service + yml); compose `:?`-forwards secret + spec §D names; both `.env.example` documented; `ProductionSafetyGuardTest` extended 4→6 (existing file — spec "none exist" was stale). Verified: guard tests 6/6, `mvn -B test` 596/0/4 skipped, gate PASS 0, prod boot placeholder→guard failure / valid→Started 10.775s. NO TOTP check (decision). Next card: M0-04 |
| 2026-12-15 | M0-04 | DONE — protect prometheus (branch `feat/m0-04-protect-prometheus`); M0-03 ff-merged to main first (`2aaa89d7`, was branch-only) | `SecurityConfig.java:91` permitAll loses `/actuator/prometheus`; explicit `hasRole("PLATFORM_ADMIN")` at `:94`; health stays public; `/actuator/info` unchanged (any-authenticated, stated). New `ActuatorPrometheusSecurityTest`: unauth 401 / PLATFORM_ADMIN 200 / WORKSHOP_ADMIN+TECHNICIAN 403 / health 200 (red-first was unauth 200). Full suite 597/0/4, gate PASS 0, live jar boot :18099 prometheus 401 + health 200. No B3 register row existed to close. New residual E-05 (blank webhook secret) added to issue-register. Next card: M0-05 |
| 2026-12-15 | M0-05 | DONE — timezone persistence end to end (branch `feat/m0-05-timezone-fix`); M0-04 ff-merged to main first (`d6d479ea`) | Backend: setter + validate-first ZoneId validation (400 `WORKSHOP_TIMEZONE_INVALID`, no partial persist), stale comment deleted, `timezone` appended to all 3 DTOs; served catalog `GET /api/v1/platform/timezones` (intl has no zone list — spec §I corrected in-card). Client: `PtDropdown` + `timezonesProvider` + form field (create default Asia/Dubai, edit pre-selects, always-send, catalog-failure fallback), key in 4 bundles + COPY.md + generated constant, 3 goldens regen'd + visually reviewed. Verified: integration 3/3, `mvn` 600/0/4, Flutter 501/335/446, analyze clean, gate PASS 0, live jar Berlin create/readback + invalid 400 + catalog 604. Workshop-admin read-only display deferred (no timezone in session Membership; plumbing follow-up). R-5 untouched (M1). Next card: M0-06 |
| 2026-12-15 | M0-06 | DONE — forgot-password backend (branch `feat/m0-06-forgot-password-backend`); M0-05 ff-merged to main first (`ff21e682`) | V160__password_reset_tokens.sql (spec V159 renumbered, repo max+1); single-use SHA-256-hashed tokens (30 min), neutral 202 request, mail link {PUBLIC_BASE_URL}/reset-password?token=… (M0-08 page path), reset revokes all sessions, audit PASSWORD_RESET_* (no email/token), counter truereport.auth.password_reset{outcome}; purgeExpired() method only. Verified: integration 5/5 (mail capture, reuse/expired/policy/invalidation/audit), mvn 605/0/4, gate PASS 0, live jar request-unknown 202 + bogus reset 400. Policy failure = existing 422 (spec §F 400 superseded). Next card: M0-07 |
| 2026-12-15 | M0-07 | DONE — auth rate limiting (branch `feat/m0-07-auth-rate-limit`); M0-06 ff-merged to main first (`0e90b9d5`) | AuthRateLimitFilter (login 30, password/request 5, password/reset 10, refresh 60, 2fa 10 per 10min/IP; 429 RATE_LIMITED envelope + Retry-After; counter + AUTH_RATE_LIMITED audit w/ ipHash only) + shared ClientIpResolver (remoteAddr default, XFF only at trusted-proxy hops) applied to PublicReportRateLimitFilter too — E-03 CLOSED. Deterministic tests: filter 8/8 + resolver 3/3 (injected clock, concurrency, eviction), integration 1/1. Verified: mvn 617/0/4, gate PASS 0, live hammer 30×401→429 Retry-After=599, health 200. Test-only budget override in src/test/resources/application.properties (shared contexts exceed 30 logins legitimately; HttpClient5 Retry-After retries caused 600s stalls before the fix). Next card: M0-08 |
