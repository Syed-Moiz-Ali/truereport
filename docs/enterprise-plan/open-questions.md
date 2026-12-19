Status: DRAFT, last updated 2026-12-10

# Open questions (UNCLEAR)

Every item below was **not verifiable from the repo** during planning.
Each lists the task card / step it blocks. Rule: an agent that hits one of
these stops and reports; it does not guess. Business items go to the founder;
technical items are resolved by the architect/developer with evidence
(logs, row counts, a spike) and then recorded here as resolved-by note.

## Must re-verify at implementation start (decisions assumed them)

| ID | Question | Blocks |
|---|---|---|
| Q01 | Row counts: is the database really empty of customer data (seed/dev rows only)? Decision #1 says no prod data — **re-verify before M0-02 rotation and before any M1 backfill** | M0-02, M1 backfill, all legacy-deletion gates |
| Q02 | Live legacy public-link token count (assumed 0 under Q01) | Legacy report retirement (post-M0, hybrid split) |
| Q03 | Prod endpoint traffic for legacy routes (assumed none under Q01) | `WorkshopJobController` retirement decision (`jobs/api/WorkshopJobController.java:23-48`) |

## Money / secrets rotation unknowns

| ID | Question | Blocks |
|---|---|---|
| Q04 | TOTP recovery-code usability if `APP_ENCRYPTION_KEY` rotates (recovery codes vs encrypted secrets at `identity/User.java:46-47`, `identity/AuthService.java:263`) | M0-02 step R4 |
| Q05 | Was `APP_ENCRYPTION_KEY` ever used as PII fallback in any real deployment (`shared/security/PiiCrypto.java:55` vs ring at `application.yml:119-120`)? | M0-02 step R4 (re-encrypt scope) |
| Q06 | Were SMTP credentials or a LibreTranslate API key ever shared outside env files (not in tracked scripts — verified)? | M0-02 step R6 |
| Q07 | Concrete AED tier numbers (entry/growth prices, seat/job allowances, overage rates) within mid-market positioning | M3 plan catalogue seeding |
| Q08 | Definition of "active user" for seat metering: enabled only, or also pending-invitation/never-logged-in users? (Seat rule itself is fixed: unique per org) | M3 entitlement engine cards |

## Codebase unknowns found during discovery

| ID | Question | Blocks |
|---|---|---|
| Q09 | `video_compress`: vendored `client/packages/video_compress` vs hosted `^3.1.4` in `client/apps/technician_app/pubspec.yaml` (lockfile has no entry) — which actually builds? | Any technician media task card |
| Q10 | Callers of `masterdata/LegacyMasterContentSource.java` (reads legacy reasons/equipment/dropdowns/localized repos, `:19-34`) | Master-content hybrid split |
| Q11 | Readers/writers of legacy tables: `guide_images`, V5 `workshop_templates/template_versions/template_items` | Their retirement cards (post-M0) |
| Q12 | `ReportService.setPdfDownload` (`reports/ReportService.java:331-333`): legacy-only? needs clean equivalent. Caller of `technicianStatus` (`:412`) unknown | ReportService hybrid split |
| Q13 | `dev/DemoDataSeeder` write targets (legacy vs platform_*) | M0-10 legacy freeze inventory |
| Q14 | Java Flyway migrations (`db/migration` package) discovery from `application.yml` SQL-only locations (flagged UNCLEAR in backend audit; `jobs/MigrationIntegrityTest.java:54` also SQL-only) | M0-09 migration-test card |
| Q15 | Full inventory of hardcoded `jdbc:mysql://localhost:3306` in tests (sampled: `identity/LoginLockoutTest.java:28-29`, `jobs/JobSecurityIntegrationTest.java:23`) | M0-09 hermetic-DB card sizing |
| Q16 | Existing guard/auth test file names and current assertions (locate under `shared/config`, `shared/security` tests) — **RESOLVED for M0-03 2026-12-15:** `shared/config/ProductionSafetyGuardTest.java` existed (FULLTEST F2) and was extended by M0-03; `shared/security` tests are `SecretCipherTest`, `PiiCryptoTest`, `PiiSearchTest`. M0-07 locates its own new filter tests at its start | M0-03/M0-07 test cards |
| Q17 | X-Forwarded-For trust behaviour of existing rate-limit filter (`reports/PublicReportRateLimitFilter.java`) | M0-07 rate-limit keying |
| Q18 | `docs/invariants.md:21-27` contradictions (unreachable Continue branch, day-bucket labelling, day-rail range) — still present? | Technician UI cards (post-M0) |
| Q19 | MySQL immutability triggers (V6/V8/V11 in `db/migration-mysql/`) on legacy tables — exact DROP choreography | Any legacy table DROP card |
| Q20 | Whether any shipped mobile build calls legacy endpoints (no min-version telemetry in repo) | Legacy endpoint retirement cards |

## Design details deliberately deferred to their module specs

| ID | Question | Blocks / decided in |
|---|---|---|
| Q21 | Org slug generation + collision suffix rule; slug editability after launch | M1 (design there; subdomain-only v1 is fixed) |
| Q22 | Cross-branch technician assignment (job in branch B by tech from A) — assumed NO in v1 | M1 confirmation; revisit only if chains demand it |
| Q23 | `platform_jobs` denormalised `organisation_id` column vs join via workshops | M1 (default: join; add only on measured need) |
| Q24 | Concrete AED invoice layout/VAT field set for manual invoicing | M3 |
| Q25 | Email reset landing page exact URL/build (API-served Thymeleaf assumed) | M0-08 |

## Resolved by founder decisions (kept for traceability, no longer open)

- Prod data today → Decision #1: none (re-verify per Q01).
- Country/currency/tax → UAE, AED + 5% VAT. Gateway → manual first, seam built.
- Hosting → own-server Compose, filesystem storage. Pricing meters → hybrid seats+jobs.
- Franchise billing → none (one subscription per organisation). Shared customer
  history → per-branch v1. SSO → fast-follow. Impersonation → skipped at MVP.

## Appended 2026-12-10 (from logic-spec + verification pass)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q26 | `video_compress`: vendored workspace package (`client/pubspec.yaml:19`) vs hosted dep (`technician_app/pubspec.yaml:40`), no lock entry | Technician media cards | Implementing dev: run pub resolution and record winner |
| Q27 | Flyway Java migrations (`server/src/main/java/db/migration/`, 12 files) applied by deployed jar? `locations` are SQL-only (`application.yml:42`) | M0-09 migration test; M1 backfill design | M0-09 migration test run |
| Q28 | Encryption key mode in any deployed env: `APP_PII_KEYS` ring vs `APP_ENCRYPTION_KEY` fallback (`PiiCrypto.java:54-76`) | M0-02 rotation R4 scope | Founder/ops (env inventory); moot if no prod data (Q01) |
| Q29 | Proxy stripping/normalising `X-Forwarded-For` in deployment (filter trusts first header, `PublicReportRateLimitFilter.java:58`) | M0-07 rate-limit keying | Ops (hosting topology); default: do not trust XFF |
| Q30 | iOS camera/photo/mic usage strings absent from `Info.plist` — does any build inject them, or are keys simply missing? | technician iOS until proven | Implementer: device build + camera test (M0-08 new card) |
| Q31 | Releases screen location in platform app; language go-live client wiring (`PlatformLanguageController` go-live endpoint vs client) | Governance/languages screens in M2 | M1 discovery card |
| Q32 | `transferUser`: present in workshop `AdminApi` (`admin_api.dart:46`), not found in platform interface grep — canonical hierarchy client? | P-G8 / M2 hierarchy reconciliation | M2 spec author |
| Q33 | Outbox writers: `platform_outbox_events` exists; current publishers NOT VERIFIABLE this pass | M2 audit/event unification (B-G9) | M2 discovery grep |
| Q34 | `setPdfDownload` clean branch existence (`ReportService.java:331-333` shows legacy context call); `technicianStatus` caller | B-G4 hybrid split cards | M2 discovery read of full ReportService |
| Q35 | Callers of `LegacyMasterContentSource` (`masterdata/LegacyMasterContentSource.java:19-34`) | Masterdata hybrid split | M2 discovery grep |
| Q36 | Readers/writers of legacy `guide_images` + V5 template tables (`workshop_templates` etc.) | Legacy retirement cards | M2 discovery (raw-SQL string inventory) |
| Q37 | Dev seeder (`dev/DemoDataSeeder`) write targets legacy vs clean | M0-10 freeze inventory completeness | M1 discovery read |
| Q38 | `DevDataInitializer` platform check under platform-role split (`:70`) | B-G13 (M2) | M2 spec (OWNER-only seeding) |
| Q39 | `adminShowcaseProvider` — RESOLVED dead (definition only, `admin_providers.dart:38`); delete or wire? | M1 shell refactor hygiene | M1 implementer (delete recommended) |
| Q40 | Platform store difference: `createPlatformUiMessageStore` (`main.dart:27`) vs shared store mechanism | M1 l10n cache work | M1 discovery read of platform l10n wiring |
| Q41 | Which breakpoint system wins per existing screen (600/1024/1440 vs 600/900/1200 vs technician 600/1200) | Part 4 standardisation enforcement | M1: standard is app-local 600/1024/1440 (decided); per-screen audit only if goldens churn unexpectedly |
| Q42 | Exact builders for workshop job sub-routes — RESOLVED in verification pass (`admin_router.dart:151-181`); recorded here to close | — | Closed 2026-12-10 |
| Q43 | Technician sign-out Drift clearing — RESOLVED: does NOT clear (`auth_controller.dart:145-163`); fix owned by T-G1/M1 | — | Closed 2026-12-10 (issue in register) |
| Q44 | Seat-meter "active user" definition (enabled only vs including pending invitations) | M3 entitlement engine | **Founder/architect decision in M3 spec** (proposed: ACTIVE-status users only) |
| Q45 | Cross-branch technician assignment (job in branch B, tech from A) — assumed NO in v1 | M1 scope | Founder confirmation in M1 spec review |
| Q46 | Concrete AED tier numbers within mid-market positioning (entry/growth prices, included seats/jobs, overage) | M3 plan seeding | **Founder** (business pricing) with M3 spec recommendation |
| Q47 | Org slug generation/collision rules + editability after launch | M1 org creation | Architect in M1 spec (proposed: generated, unique-suffixed, immutable after first public link issued) |
| Q48 | Workshop `hydrate`/`hydrate` none. Generic: full `jobs` feature screens/validation copy beyond endpoints (per-screen empty/error copy) — NOT exhaustively read | Part 3 screen inventory precision | Part 3 author (read on demand per screen) |

## Appended 2026-12-10 (NO 2FA decision)

- **DECISION CHANGE: NO 2FA** — 2FA/TOTP not needed: not enforced, no enrol
  UI, no verify UI, no recovery-code UI; server TOTP code stays dormant (flag
  off), removal optional later cleanup. Supersedes W-G1/P-G2, M0 rule G7, the
  M0-08 TOTP scope, and the `ADMIN_TOTP_REQUIRED` flip (M0-03/§0.2).
  `ProductionSafetyGuard` must NOT require TOTP; TOTP guard test dropped.
  Q04 (recovery-code usability under key rotation) is now moot for enrolment
  purposes but R4 rotation caution for TOTP-secret decryption still applies
  if the dormant code is ever enabled. Kept: password policy, lockout, M0-07
  (XFF fix), forgot-password, placeholder-secret guard tests, iOS plist card,
  reconnect-sync tests.
- **Q49 (new open item):** optional later — re-evaluate 2FA for
  PLATFORM_ADMIN before enterprise/SSO sales (SSO in Phase 5 will cover most
  customers). Blocks: M5 SSO design decision point. Who: Founder.

## Appended 2026-12-10 (from Part 2e cross-cutting maps)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q50 | Decline target job status after technician declines (assignmentStatus=DECLINED verified; job status not read, `TechnicianInspectionService.java:518,535`) | State-diagram precision; M2 hygiene | M2 discovery read |
| Q51 | Acknowledge target status (`WorkshopJobAdminService.java:1313` not fully read) | State-diagram precision | M2 discovery read |
| Q52 | Is `COMPLETED` a real server job status or legacy/client-only vocabulary? Server complete → `PENDING_REVIEW` (`:720-723`) | Status vocabulary freeze (X-G2) | M2 discovery (store status checks) |
| Q53 | Publication overlay exact storage (separate column vs status overloading `PUBLISHED`) | M1 org/public-link design | M1 discovery (`platform_jobs` schema read) |
| Q54 | Org suspension effect on live public links (recommendation: links stay readable, new publishing blocked) | M3 billing enforcement design | **Founder** (business/legal) |
| Q55 | Public-report rate limit window for `LIMIT=240` (`PublicReportRateLimitFilter.java:23` — per-minute assumed earlier, window not re-read) | M0-07 limiter parity tests | M0 implementer reads filter fully |
| Q56 | Full status sets for reports/delivery/templates (grep this pass was partial) | M2/M5 state machines | Module spec authors per module |
| Q57 | Multipart vs evidence-size conflict (prod 10MB vs client 15/20MB) is code-resolved as a mismatch (X-G1); effective prod limit when uploads travel via init→PUT→complete (bypasses multipart?) NOT VERIFIABLE statically | M1 file-size alignment card | Backend dev: trace content-upload path vs multipart config |

## Appended 2026-12-10 (Part 3B pre-mortem closures)

- **Q50 CLOSED:** decline target = `IN_PROGRESS` if started, else `DRAFT`/`SCHEDULED`
  (`TechnicianInspectionService.java:524-526`); assignmentStatus=DECLINED.
- **Q51 CLOSED:** acknowledge does not change status (history status→same status,
  `WorkshopJobAdminService.java:1324-1329`); close requires acknowledgedAt (`:1346`).
- **Q54 CLOSED by founder decision:** suspended org keeps public links readable;
  blocks only new publishing/jobs/users (`00-decisions.md` #9).
- **Q57 PARTIALLY RESOLVED:** evidence/vehicle uploads are octet-stream PUTs
  (`TechnicianInspectionController.java:171-177`) bypassing multipart limits;
  founder decision #10 sets multipart 50MB/55MB + octet cap 50MB + proxy ≥50MB.
  Remaining verification (pre-pilot, M1 card): upload 15MB video/20MB photo through
  prod profile and record result.
- **Q58 (new):** secondary indexes on `platform_jobs` beyond PK/FK (V105 grep showed
  PK/FK in first 15 index lines) — full index inventory needed for M1 org-aggregate
  query plan. Blocks: M1 index card. Who: M1 discovery.
- **Q59 (new):** public-report rate-limit window for `LIMIT=240`
  (`PublicReportRateLimitFilter.java:23`) — per-minute assumed earlier, full filter
  not re-read. Blocks: M0-07 parity tests. Who: M0 implementer.

## Appended 2026-12-10 (Part 5 closures + new founder decisions)

- **Historical-record decision (founder):** `verification-pass.md` and
  `ui-audit-and-feasibility.md` keep their TOTP/2FA mentions as records of
  what was verified at the time; the NO-2FA appendices in other files govern.
- **Q50/Q51/Q54 CLOSED** (see Part 3B append above: decline/acknowledge read;
  suspension semantics decided #9).

## Appended 2026-12-11 (localization initiative)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q110 | German (`de`): V159 adds German to setup + workshop inits `de` dates, but no `de.json` UI catalog exists. Keep as 5th UI language (produce translations) or drop until translated? Default: drop from init lists, dormant DB row — **ANSWERED 2026-12-16: default adopted (drop `de` from init lists until a `de` catalog exists; DB setup row dormant); see `00-decisions.md` 2026-12-16 + L0-01 §B5 evidence** | L0-01, L1-01 | **Founder — answered 2026-12-16** |
| Q111 | Central content-translation review queue after inline item tabs (L3): keep standalone queue or inline-only? Default: keep only if pilot volume justifies | L3-01 | Founder/architect at pilot data |
| Q112 | gen-l10n structure: shared package vs per-app `l10n.yaml` (default: shared package, per-app ARBs) — **default accepted for L1 on 2026-12-16 unless objected (see `00-decisions.md` 2026-12-16)** | L1-01 | Architect (default stands unless founder objects) |
| Q113 | Repo Flyway max is now V159 (German) — all module-spec numbers V159+ are proposals; renumber at implementation (max+1 rule) | Every migration card | Dev (process, noted in AGENT-PLAYBOOK) |
- **Q60 (new):** platform sub-roles OWNER/BILLING/SUPPORT_RO — recommended
  default (b) plan-for in M2. Blocks: M2-01. Who: **Founder** (confirm D1).
- **Q61 (new):** AED tier numbers/allowances (D4). Blocks: M3 plan seeding.
  Who: **Founder** (recommended default in readiness file §3).
- **Q62 (new):** seat-meter "active" definition (D2, refines Q44) and
  area-manager billing visibility (D6). Blocks: M3 meter design. Who:
  Founder/architect (defaults recorded in readiness file §3).

## Appended 2026-12-10 (from M3 spec)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q75 | Proposed AED tier table (Starter 149 / Growth 449 / Enterprise 1499, allowances §D of M3) — founder confirm or adjust numbers | M3-01 seed | **Founder** (D4) |
| Q76 | Overage pricing (proposed AED 1/job beyond included, seats hard-block) + trial length 14d/grace 14d defaults | M3-01/M3-05 | **Founder** |
| Q77 | Invoice PDF layout source: reuse Chromium report pipeline with new document type vs simpler template (M3-03 decides; plain layout, no branding) | M3-03 | Architect in card |
| Q78 | Seat counting at invite-accept vs create (spec: create/accept both check; pending invites don't consume) — confirm | M3-02 | Founder/architect (D2 default: ACTIVE only) |
| Q79 | Gateway choice + webhook secret provisioning (Razorpay vs Stripe) — seam only in M3 | M3-08 follow-up (M5) | **Founder** |
| Q80 | Storage snapshot source on filesystem storage: walk `orgs/{oid}/` prefix sums vs DB size columns (no size column in clean tables verified) | M3-05 | M3 implementer (walk default) |

## Appended 2026-12-10 (from M1 spec)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q66 | Refresh-token selection storage: proposed columns on `refresh_tokens` (V161) vs separate session-selection rows — M1-03 implementer chooses, simpler wins | M1-03 | Architect in M1-03 card |
| Q67 | Denormalised `platform_jobs.organisation_id` (proposed V162) vs join-via-workshops only — spec chooses denorm; confirm no reporter objects | M1-04 | Architect (spec default stands unless founder objects) |
| Q68 | Slug character set/transliteration for Arabic names (workshops may have Arabic names; slug generation rules §G.7 proposed latin-only + suffix) | M1-04 backfill | Architect + founder eyeball of backfill report |
| Q69 | Octet-stream cap mechanism (filter vs controller check) and exact error code for >50MB evidence PUT | M1-08 | Backend dev in card |
| Q70 | Drift v2 upgrade on multi-user shared devices: unattributable legacy rows wiped or kept? Proposed: wipe unattributable (no user col existed) | M1-11 | Architect (spec default stands) |

## Appended 2026-12-10 (technician job creation)

- **DECISION CHANGE: TECHNICIAN CAN CREATE JOBS** — design + defaults D-J1..D-J5
  in `technician-job-creation.md` §2.7. Q45 (cross-branch tech assignment) is
  **not** reopened by this: self-created jobs are always in the creator's branch.
- **Q63 (new):** suspended-org offline replay — proposed rejected-but-retained
  (syncs after reactivation). Blocks: JC-08/M3. Who: Founder confirm.
- **Q64 (new):** consent capture for technician-created jobs (admin path has
  `consentGranted` boolean, `WorkshopJobAdminService.java:553`) — same field
  accepted from technician device, or workshop must confirm later? Proposed:
  same field, captured on device. Blocks: JC-06 form. Who: Founder/architect.
- **Q65 (new):** per-technician create rate limit value (proposed 30/day/tech
  as M3 meter sub-limit). Blocks: JC-08. Who: Architect in M3 spec.

## Appended 2026-12-10 (from M4 spec)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q81 | Logo serving mode: public-read org-prefix key vs signed URLs (spec defaults public-read + cache headers) | M4-01/M4-02 | Architect (default stands unless founder objects) — M4-02: authenticated org logo GET shipped; public serving deferred to M4-05, default (public-read key + 1-day cache) stands |
| Q82 | SVG logos excluded v1 (png/jpg only) — confirm acceptable for pilot brands | M4-01 | Founder |
| Q83 | Per-org PWA manifest (name/icons) deferred — confirm TrueReport install name acceptable v1 | M4-04 | Founder |
| Q84 | Contrast minimums adopted (4.5 text / 3.0 large) — any brand needing lower for decorative-only accent? | M4-02 | Architect (WCAG defaults stand) — M4-02: adopted 4.5 text / 3.0 UI (primary vs white; accent vs white and black); no decorative-accent exemption |
| Q85 | Email From address stays platform relay v1 (org display-name only) — SPF/DKIM per-org domain later | M4-05 | Founder (M5+ candidate) |

## Appended 2026-12-10 (from M2 spec)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q71 | Template `REJECTED` status existence (grep partial this pass; approve/reject actions verified client-side) | M2-02 vocabulary freeze | M2-02 discovery read of PlatformTemplateService |
| Q72 | `platform_audit_events` backfill of legacy `audit_events` rows: copy-all vs freeze-readonly archive? Spec proposes freeze (no copy) + drop M6 | M2-02 | Architect (default stands unless founder objects) |
| Q73 | Reasons/equipment/dropdowns clean-table column parity (entities not fully re-read this pass) | M2-03 V169 | M2-03 implementer reads entities first |
| Q74 | Legacy traffic evidence duration: 14 days zero-call proposed (M2-05) — with no prod data, is log evidence or code-evidence (no callers) sufficient to skip window? | M2-05 | Founder/architect (recommend: code-evidence + counter smoke suffices pre-pilot) |
| Q86 | Wildcard DNS + wildcard TLS cert + reverse proxy on own-server Compose (infra precondition for M4-04 subdomain work; also M6 card) | M4-04, M6 | Ops/founder (hosting decision #4 execution) — M6-01 shipped the Compose proxy + Caddyfile (wildcard cert mount, Host passthrough, DNS-01 runbook); remaining = wildcard DNS records + certificate issuance + deployment |
| Q87 | Mobile SSO return deep-link scheme (app-link/universal-link verification — platform domains per org subdomain possible) | M5-09 | Architect in card |
| Q88 | SMS/WhatsApp vendor choice (endpoint/key env names assigned at M5-05/06) | M5-05, M5-06 | **Founder** |
| Q89 | API-key branch binding default: null workshop = org-wide read-only vs write-needs-branch (spec §E) — confirm | M5-02 | Architect (spec default stands unless founder objects) |
| Q90 | Off-host backup target (second provider/location) + encryption key custody | M6-02 | **Founder** (ops) — M6-02 shipped the mechanism 2026-12-18 (`BACKUP_TARGET` local/rclone + `BACKUP_ENCRYPTION_KEY`); remaining: name the target and the custody owner |
| Q91 | Error-tracking choice: GlitchTip self-hosted (proposed) vs hosted Sentry | M6-08 | Architect/founder |
| Q92 | Default retention days proposed 365 (org NULL default) + evidence retention value — legal confirm | M6-09 | **Founder** (+accountant/legal) |
| Q93 | Registry choice for container images (GHCR vs private) | M6-04 | Architect (default: GHCR private) |
| Q94 | PDPL/GDPR: DPA template + breach runbook ownership (can be fractional/external DPO) | M6-11, M7 legal | **Founder** |

## Appended 2026-12-10 (operating-system pass — inconsistencies found)

| ID | Inconsistency | Resolution adopted |
|---|---|---|
| Q99 | JC-08 has no standalone card row in M3 spec (folded into M3-02 core + M3-04 sweep; exists as card in technician-job-creation.md §2.9) | PROGRESS.md lists JC-08 depending on M3-02; M3 spec governs |
| Q100 | Issue-register pre-M1 card references used *proposed* M1 numbering (e.g. R-1 → "M1-04") that differs from final M1 spec numbering (M1-04 = org schema; tenant-keyed providers = M1-06) | M1 spec numbering governs; register rows amended only for severity-critical refs (W-G5/R-1 now M1-06/M1-04-protocol) |
| Q101 | Flyway V159 double-proposed (M0 password-reset vs M1 org tables) | Rule recorded in AGENT-PLAYBOOK §c: first merge owns V159, other renumbers; specs already note clash |
| Q102 | Forward dependency M4-04 → M6-01 (later module number, earlier execution) | Documented intentional exception; M6-01 scheduled before M4 web work |
| Q103 | JC-03 template-builder checkbox surface sits in platform app (M2 console territory) but card lives in M1 | JC-03 executes in M1 with platform-app touch noted; M2-04 console work must not redo it |
| Q104 | M2-05 (410) vs M6-10 (drops) split across modules for same legacy path — intentional two-step, ensure implementers don't read as duplicate work | Standing note in both specs; evidence artifact lives with M2-05 |
| Q95 | Signup captcha: default OFF (email verification + rate limits primary); enable Turnstile/hCaptcha if abuse observed | M7-02 | Founder/architect (default stands) |
| Q96 | Demo org identification: proposed `organisations.is_demo` column (V182) vs slug-only check | M7-04 | Architect (column proposed) |
| Q97 | Marketing apex domain name (host for landing/pricing; org subdomains hang under it) | M7-05, M6-01 | **Founder** — M7-05 shipped 2026-12-18 with the `your-domain.com` placeholder (marketing/config.js + deploy/.env APEX_DOMAIN); fill when the domain is chosen |
| Q98 | Support mailbox address + published response target (1 business day proposed) | M7-07 | **Founder** (address choice) |
| Q125 | Outdated-translation marking on dynamic source edits: verify per-entity mechanics in DynamicContentTranslations/TG gates during L0; add if absent | L3-01 | Dev (L0-01 inventory) | RESOLVED L3-01 2026-12-16: canonical-write stale marking already exists for ContentAuthoring-routed entities (`ContentChangePublisher.fieldChanged` marks STALE on source_hash mismatch; pinned by `ContentChangePublisherTest`), but the platform item source paths did not use it (en edit deleted overlays; standardSpec edits left rows REVIEWED while stale). Added `ContentTranslationStore.markStaleWhereSourceChanged` + `DynamicContentTranslations.markSourceChanged`, called from `PlatformContentStore.updateTranslation`/`updateMetadata`; `TranslationGate` reads the stored status, so stale rows now block publish instead of silently serving English. |

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.

## Appended 2026-12-16 (management-controlled technician assignment)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q137 | Transfer with in-progress/unsynced work: block transfer until synced, or allow with management recovery queue? Proposed default: allow transfer, keep local work recoverable; old branch data never migrates | M2-06, M1-11 | **Founder** |
| Q138 | Cross-organisation technician transfer authorization shape: Platform Admin only (default) vs dual org-owner approval | M2-06 | **Founder** |

## Appended 2026-12-16 (Templates initiative)

| ID | Question | Blocks | Who answers |
|---|---|---|---|
| Q139 | Template publication governance: OWNER direct publish, others need approval (brief §12 proposal) | TPL1-02 | **Founder** |
| Q140 | Offline-created jobs on retired templates: accept retained config vs block with recovery | TPL5-01 | **Founder** - M1-12 applied the documented default: an offline replay of an already-created job pins from the captured immutable version (accept retained config); new online jobs on a retired template stay blocked. Block-with-recovery remains the founder's alternative |
| Q141 | Optional stages in pilot offering or post-pilot (default: post-pilot unless a pilot service needs them) | TPL4-01 | **Founder** |
| Q142 | AREA_MANAGER template edit rights (default read-only) | TPL2-01 | **Founder** |
| Q143 | job.scope/service_type mapping semantics (audit item - fix vs keep after TPL0-01 evidence) | TPL3-02 | Architect (evidence first) |
