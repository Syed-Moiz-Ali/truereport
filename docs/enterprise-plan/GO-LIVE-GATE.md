Status: DRAFT, last updated 2026-12-16

# GO-LIVE GATE — final end-to-end checklist across M0–M7

Owner column: founder (F) or implementing dev (D) or accountant/legal (L).
Evidence column must contain a link/command/test name — no bare ticks.

| # | Check | Owner | Evidence |
|---|---|---|---|
| **Security** | | | |
| S1 | No secrets in repo/history (gitleaks full-history clean post-purge) | D | |
| S2 | Prod boot fails on placeholder secrets; prometheus authenticated-only | D | |
| S3 | Auth rate limiting + account lockout enforced; XFF not trusted by default | D | |
| S4 | Pen-test completed, criticals/highs fixed (M6-11 pack) | D+L | |
| S5 | TLS everywhere (wildcard cert), HSTS, proxy body limit ≥50MB | D | |
| S6 | Break-glass OWNER recovery drilled (M2 appendix) | F+D | |
| **Tenancy isolation** | | | |
| T1 | Cross-branch/cross-org probes → neutral 404 (isolation suite green) | D | |
| T2 | Branch switch shows zero stale data (providers + Drift + router state) | D | |
| T3 | AREA_MANAGER sees only assigned branches (client + server) | D | |
| T4 | Platform guard: non-platform sessions rejected in platform app | D | |
| **Billing / suspension** | | | |
| B1 | Plans seeded (founder-confirmed AED tiers, Q75); VAT math fixtures pass | F+D | |
| B2 | Suspension matrix (decision #9): new jobs/publish/users blocked, links readable, login works | D | |
| B3 | First real invoice issued with accountant-confirmed tax format | F+L | |
| B4 | Dunning emails proven on staging (fake SMTP capture) | D | |
| **White-label** | | | |
| W1 | Branded demo org renders brand in sign-in/shell/PDF/email/public page | D | |
| W2 | Unbranded org pixel-identical to pre-M4 goldens | D | |
| W3 | Legacy-host links + QR codes still resolve after subdomain launch (R-3) | D | |
| **Localization (L0–L6)** | | | |
| LC1 | Static UI text is bundled ARB per app; no runtime manifest/bundle fetch (offline-first) | D | Per-app boot proofs with a throwing fetcher and zero calls: `client/apps/platform_admin_app/test/bundled_locale_test.dart:61`, workshop `:70`, technician `:278` (airplane-mode shell `:317`) |
| LC2 | English fallback for a missing locale key, never blank | D | `client/packages/l10n/test/arb_fallback_test.dart:26`; `client/packages/l10n/test/ui_bridge_test.dart:103`; technician `bundled_locale_test.dart:479` |
| LC3 | Exactly 4 UI locales (en/ar/es/fr, no de) from one shared constant | D | `client/packages/l10n/test/bundled_locale_test.dart:33`; de-excluded pins workshop `bundled_locale_test.dart:203`, technician `:552` |
| LC4 | Arabic RTL layout verified | D | 55 `*_rtl.png` goldens (platform 19, workshop 19, technician 17) + ar RTL assertions in each app's bundled test (`:75` / `:84` / `:297`) |
| LC5 | Report language is an explicit parameter independent of UI language | D | `server/…/reports/PublicReportCompletionTest.java:295` (es chrome over en content), `:320` (ar chrome flips RTL); `ReportServiceCoverageTest.java:269`; `PublicReportPdfRenderTest.java:134` |
| LC6 | Tenant language subset/default isolated per organisation | D | `server/…/localization/OrganisationLanguageIntegrationTest.java:185`; client filter `client/packages/l10n/test/bundled_locale_test.dart:160` |
| LC7 | Legacy localization system removed (no parallel permanent system) | D | `docs/qa/loc-simplification/L5-01-REPORT.md` (grep-zero + suites green); V170 removed the UI_MESSAGE rows |
| LC8 | Rollback = `pre-loc-simplification` tag + `exports/l5-final` | D | `docs/qa/loc-simplification/L6-READINESS.md` §4 (restore procedure) + `exports/l5-final/README.md` |
| LC9 | Playwright journeys on staging | D | **PENDING M6-03** (staging environment does not exist; harness `tools/e2e/README.md`) — see `L6-READINESS.md` §2 |
| **Backups / restore** | | | |
| O1 | Nightly encrypted backup running ≥14 consecutive days | D | |
| O2 | Restore drill timed ≤ RTO 4h, recorded, by named restore owner | F+D | |
| O3 | Staging = prod artifacts (pipeline), promotion rehearsed | D | |
| **Monitoring** | | | |
| O4 | Dashboards live (jobs funnel, delivery, storage, auth); alerts fire on seeded faults | D | |
| O5 | Error tracking capturing client+server sample error; uptime checks green 7d | D | |
| **Legal / product** | | | |
| L1 | Terms/Privacy/DPA/subprocessors published, version-dated (accountant-reviewed invoice format) | F+L | |
| L2 | Backup-residual disclosure in Terms (M6 checklist #5) | F | |
| L3 | Pricing page = DB plans, AED excl. VAT labelled; competitor check done (Q75) | F | |
| **Support** | | | |
| P1 | support@ mailbox monitored; published response target met in pilot | F | |
| P2 | Help centre live; in-app support links work | D | |
| **Rollback** | | | |
| R1 | Previous-release rollback rehearsed on staging (image digest + config) | D | |
| R2 | DB restore path rehearsed (O2 covers); Flyway expand-phase separations verified | D | |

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
  pilot gate in PROGRESS.md Milestones; only then M7-05 public signup enabled
  (`SIGNUP_ENABLED`) for self-serve launch.
- **Abort triggers:** any cross-tenant data exposure, restore failure >RTO,
  payment/invoice format rejected by accountant → pause, fix, re-drill.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
