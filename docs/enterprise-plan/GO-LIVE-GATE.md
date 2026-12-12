Status: DRAFT, last updated 2026-12-10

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
