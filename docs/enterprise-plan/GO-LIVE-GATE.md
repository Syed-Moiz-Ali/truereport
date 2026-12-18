Status: DRAFT, last updated 2026-12-18 (M7-08)

# GO-LIVE GATE — final end-to-end checklist across M0–M7

Owner column: founder (F) or implementing dev (D) or accountant/legal (L).
Evidence column must contain a link/command/test name — no bare ticks.
Rows ticked for the first time by M7-08 carry their evidence; rows that are
still genuinely pending say what is done and what is missing.

| # | Check | Owner | Evidence |
|---|---|---|---|
| **Security** | | | |
| S1 | No secrets in repo/history (gitleaks full-history clean post-purge) | D | **Pending:** history purge deferred (2026-12-15 exception, `00-decisions.md`). Current tree is env-only and guarded: `SecretPlaceholderConfigTest`, `ProductionSafetyGuardTest`; full-history scan after the purge is not possible yet |
| S2 | Prod boot fails on placeholder secrets; prometheus authenticated-only | D | DONE: `ProductionSafetyGuardTest` 10/10 (placeholder secrets refused at prod boot), `SecretPlaceholderConfigTest` (no non-empty defaults), `ActuatorPrometheusSecurityTest` (OWNER/legacy ADMIN 200; BILLING, SUPPORT_RO, workshop, technician 403; unauth 401), Caddy 404s `/actuator/*` except health (`tools/gate_proxy_config.js` PASS) |
| S3 | Auth rate limiting + account lockout enforced; XFF not trusted by default | D | DONE: `AuthRateLimitFilterTest` 10/10, `ClientIpResolverTest` 3/3, `AuthRateLimitIntegrationTest` 1/1 (M0-07); XFF honoured only at `TRUSTED_PROXY_HOPS` |
| S4 | Pen-test completed, criticals/highs fixed (M6-11 pack) | D+L | **Pack done, engagement pending:** `docs/qa/m6-11/PEN-TEST-READINESS.md` + `SECURITY-FACTS.md`; the external pen-test and the fixes are founder/external follow-up |
| S5 | TLS everywhere (wildcard cert), HSTS, proxy body limit ≥50MB | D | **Config done, deployment pending:** `deploy/proxy/Caddyfile` (HTTPS 308, HSTS, 60MB > 50MB octet cap, actuator 404) + `tools/gate_proxy_config.js` PASS (M6-01); upload caps M1-08: `UploadLimitConfigTest` 3/3, `EvidenceUploadLimitInterceptorTest` 5/5, `EvidenceUploadLimitHttpTest` 3/3. Wildcard DNS/TLS issuance is ops (`deploy/REVERSE-PROXY.md`) |
| S6 | Break-glass OWNER recovery drilled (M2 appendix) | F+D | **Pending:** documented only (M2 FIXES.3); no drill yet |
| **Tenancy isolation** | | | |
| T1 | Cross-branch/cross-org probes → neutral 404 (isolation suite green) | D | DONE: cross-tenant assertions in `OrgBrandingApiIntegrationTest` (foreign logo 404), `CustomerBillingApiIntegrationTest` (foreign invoice/PDF 404), `ApiKeyAuthIntegrationTest` (foreign branch refused), `WebhookIntegrationTest` (other org never receives events), `OrgDataRightsIntegrationTest` (other org never exported), `JobSecurityIntegrationTest` (cross-branch job 404) |
| T2 | Branch switch shows zero stale data (providers + Drift + router state) | D | DONE: `client/apps/workshop_admin_app/test/tenant_switch_test.dart` (tenant switch protocol ×9: reload under the new key shows no rendered old value, org switch re-home, switcher visibility) + `client/packages/auth` select-repository tests ×3 (M1-06) |
| T3 | AREA_MANAGER sees only assigned branches (client + server) | D | DONE: server filtering `JwtV2ScopeIntegrationTest` 8/8 (M1-03 accessible branches) + `tenant_switch_test.dart` area-manager branch list is exactly the served memberships + `settings_test.dart` area-manager read-only sections (M1-06/M4-06) |
| T4 | Platform guard: non-platform sessions rejected in platform app | D | DONE: `platform_guard_test.dart` 4/4 + router widget test (workshop session lands on `/unauthorized`) (M1-01); platform app 491/491 |
| **Billing / suspension** | | | |
| B1 | Plans seeded (founder-confirmed AED tiers, Q75); VAT math fixtures pass | F+D | **Tiers pending founder (Q75).** VAT math already proven: `InvoiceMoneyTest` 3/3 (149.00 AED → 7.45 VAT), `InvoicingIntegrationTest` 10/10; V174 seeded STARTER/GROWTH/ENTERPRISE as PROPOSED values |
| B2 | Suspension matrix (decision #9): new jobs/publish/users blocked, links readable, login works | D | DONE: `SuspensionSweepTest` 10/10, `SuspensionSweepIntegrationTest` 5/5, `SuspensionPublicLinkTest` 1/1 (published link stays readable), `EntitlementServiceTest` 19/19 (M3-02/M3-04) |
| B3 | First real invoice issued with accountant-confirmed tax format | F+L | **Pending:** no real invoice issued; format confirmation is accountant work |
| B4 | Dunning emails proven on staging (fake SMTP capture) | D | **Scheduler done, staging pending:** `DunningSchedulerTest` 13/13, `DunningSchedulerIntegrationTest` 4/4 (M3-05); Mailpit capture on staging (M6-03 overlay) not yet run |
| **White-label** | | | |
| W1 | Branded demo org renders brand in sign-in/shell/PDF/email/public page | D | **Per-surface code proven, demo branding pending:** `BrandedReportRenderTest` 4/4, `PublicBrandingApiIntegrationTest` 5/5, `PublicReportPdfRenderTest` 3/3 (M4-05); client `tenant_branding` tests (auth 69/69) and M4-07 sweep suites (workshop 430/430, technician 582/582). The demo tenant itself still uses the platform default brand |
| W2 | Unbranded org pixel-identical to pre-M4 goldens | D | DONE: M4-07 golden re-baseline compared every suite clean with zero goldens changed; `BrandProfileTest` 8/8 (unbranded identity, unsafe input → defaults) |
| W3 | Legacy-host links + QR codes still resolve after subdomain launch (R-3) | D | **Pending:** needs the subdomain deployment (M6-01 ops) |
| **Localization (L0–L6)** | | | |
| LC1 | Static UI text is bundled ARB per app; no runtime manifest/bundle fetch (offline-first) | D | Per-app boot proofs with a throwing fetcher and zero calls: `client/apps/platform_admin_app/test/bundled_locale_test.dart:61`, workshop `:70`, technician `:278` (airplane-mode shell `:317`) |
| LC2 | English fallback for a missing locale key, never blank | D | `client/packages/l10n/test/arb_fallback_test.dart:26`; `client/packages/l10n/test/ui_bridge_test.dart:103`; technician `bundled_locale_test.dart:479` |
| LC3 | Exactly 4 UI locales (en/ar/es/fr, no de) from one shared constant | D | `client/packages/l10n/test/bundled_locale_test.dart:33`; de-excluded pins workshop `bundled_locale_test.dart:203`, technician `:552` |
| LC4 | Arabic RTL layout verified | D | 55 `*_rtl.png` goldens (platform 19, workshop 19, technician 17) + ar RTL assertions in each app's bundled test (`:75` / `:84` / `:297`) |
| LC5 | Report language is an explicit parameter independent of UI language | D | `server/…/reports/PublicReportCompletionTest.java:295` (es chrome over en content), `:320` (ar chrome flips RTL); `ReportServiceCoverageTest.java:269`; `PublicReportPdfRenderTest.java:134` |
| LC6 | Tenant language subset/default isolated per organisation | D | `server/…/localization/OrganisationLanguageIntegrationTest.java:185`; client filter `client/packages/l10n/test/bundled_locale_test.dart:160` |
| LC7 | Legacy localization system removed (no parallel permanent system) | D | `docs/qa/loc-simplification/L5-01-REPORT.md` (grep-zero + suites green); V170 removed the UI_MESSAGE rows |
| LC8 | Rollback = `pre-loc-simplification` tag + `exports/l5-final` | D | `docs/qa/loc-simplification/L6-READINESS.md` §4 (restore procedure) + `exports/l5-final/README.md` |
| LC9 | Playwright journeys on staging | D | **Pending:** M6-03 ships the staging overlay, but no staging host/DNS exists yet (ops) — harness `tools/e2e/README.md`, see `L6-READINESS.md` §2 |
| **Backups / restore** | | | |
| O1 | Nightly encrypted backup running ≥14 consecutive days | D | **Pending:** mechanism shipped (M6-02: `deploy/backup/backup.sh`, `BackupCryptoTest` 6/6, `BackupScriptsTest` 6/6); no schedule has run 14 days yet |
| O2 | Restore drill timed ≤ RTO 4h, recorded, by named restore owner | F+D | **Tooling done, recorded drill pending:** `deploy/backup/restore-drill.sh` (isolated schema, all-table count compare, RTO check), `BackupRestoreDrillTest` (CI hermetic container), runbook `deploy/BACKUP-RESTORE.md`; needs the production-like host and the named owner (Q90) |
| O3 | Staging = prod artifacts (pipeline), promotion rehearsed | D | **Pending:** staging overlay M6-03 + digest promotion M6-04 shipped (`deploy/promote.sh`); no staging host yet |
| **Monitoring** | | | |
| O4 | Dashboards live (jobs funnel, delivery, storage, auth); alerts fire on seeded faults | D | **Config done, deployment pending:** `deploy/observability/` (2 dashboards, 16 alerts incl. the M7-08 signup-captcha rule) + `tools/gate_observability.js` PASS; fault-injection checklist in `deploy/OBSERVABILITY.md` §9 has not run on a live stack |
| O5 | Error tracking capturing client+server sample error; uptime checks green 7d | D | **Pending:** M6-08 seam shipped (`ErrorTrackingService`, Sentry-compatible sender, external pinger on `/actuator/health`); no 7-day uptime history exists |
| **Legal / product** | | | |
| L1 | Terms/Privacy/DPA/subprocessors published, version-dated (accountant-reviewed invoice format) | F+L | **Templates only:** `marketing/terms.html`, `privacy.html`, `dpa.html` are DRAFTs with `[FOUNDER-LEGAL]` markers (M7-06); lawyer review + publication pending (Q92/Q94) |
| L2 | Backup-residual disclosure in Terms (M6 checklist #5) | F | **Pending** founder/legal |
| L3 | Pricing page = DB plans, AED excl. VAT labelled; competitor check done (Q75) | F | **Page done, founder checks pending:** `marketing/pricing.html` renders `GET /api/v1/public/plans` (`PublicPlansEndpointTest` 2/2, M7-05); Q75 tier confirmation and the competitor check are founder work. Apex domain Q97 still a placeholder |
| **Support** | | | |
| P1 | support@ mailbox monitored; published response target met in pilot | F | **Pending:** `marketing/support.html` + `docs/SUPPORT.md` published target (M7-07); mailbox address is a Q98 placeholder and no pilot has run |
| P2 | Help centre live; in-app support links work | D | **Content + app done, deployment pending:** `marketing/help.html` + 6 articles (M7-06), workshop support card (6 tests, M7-07); domain/URLs are Q97/Q98 placeholders |
| **Rollback** | | | |
| R1 | Previous-release rollback rehearsed on staging (image digest + config) | D | **Pending:** `deploy/promote.ps1 -Rollback` shipped (M6-04); no staging host to rehearse on |
| R2 | DB restore path rehearsed (O2 covers); Flyway expand-phase separations verified | D | **Expand/enforce verified in the migration history** (e.g. M1-04 V161-V164, JC-01 V171, M7-04 V189); the restore rehearsal is O2, still pending |

## Pilot plan

- **Who:** 2–3 design-partner single workshops (UAE), founder-onboarded manually
  (platform-created orgs — public signup stays disabled until pilot exit).
- **Duration:** 4 weeks live + 1 week review.
- **Covers:** technician daily jobs incl. offline creation, workshop review/publish,
  customer public links, manual invoicing at trial→paid conversion.
- **Success metrics:** ≥90% jobs completed in-app; zero cross-tenant incidents;
  restore drill passed during pilot; support first-response ≤1 business day;
  ≥1 pilot converts to paid Starter/Growth invoice.
- **Exit criteria:** all S/T/B rows above checked with evidence; founder signs
  pilot gate in PROGRESS.md Milestones; only then public signup enabled
  (`SIGNUP_ENABLED`) for self-serve launch.
- **Abort triggers:** any cross-tenant data exposure, restore failure >RTO,
  payment/invoice format rejected by accountant → pause, fix, re-drill.

### Pilot-gate status 2026-12-18 (M7-08)

Code-side preconditions are green; what remains is deployment, external
engagement and founder sign-off. Details and evidence per row in the table above.

- **Proven in-repo:** M2 authz matrix (`PlatformSubRolesIntegrationTest`,
  `OrgPermissionTest`), M3 suspension matrix (`SuspensionSweepTest`,
  `SuspensionSweepIntegrationTest`, `SuspensionPublicLinkTest`,
  `EntitlementServiceTest`), cross-tenant isolation assertions (T1),
  tenant-switch protocol (T2/T3), platform guard (T4), localization/ARB
  (LC1–LC8), unbranded pixel parity (W2), TLS/proxy configuration
  (`tools/gate_proxy_config.js`), upload limits (M1-08 tests), restore-drill
  tooling (`deploy/backup/restore-drill.sh` + `BackupRestoreDrillTest`),
  pen-test pack (`docs/qa/m6-11/PEN-TEST-READINESS.md`).
- **Pending:** staging host + DNS + wildcard certificate (Q86/Q97), staging
  Playwright journeys (LC9), pen-test engagement and fixes, 14-day backup
  history and a recorded restore drill (Q90), fault-injected alert proof,
  founder-confirmed plan tiers (Q75), legal review/publication (Q92/Q94),
  mailbox and response target (Q98), pilot workshops, and the founder's
  signature on this gate.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
