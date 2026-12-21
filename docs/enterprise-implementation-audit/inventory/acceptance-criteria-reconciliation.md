# Acceptance Criteria Reconciliation (roll-up)

All 156 explicit acceptance criteria extracted from the plan, mapped to the
classified requirement cards that own them. This is an aggregate disposition per AC
(worst state among its owning cards), not an individual hand-read proof; the module
audits carry the criterion-level detail. `GATE_DONE`/`GATE_PENDING` are the GO-LIVE
gate rows by their recorded evidence; `FOUNDER_ACTION` items are founder-only tasks,
not software requirements.

| AC | Section | Disposition | Cards | Criterion |
|---|---|---|---|---|
| AC-0001 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | No literal secrets in tracked files (grep pattern clean) + full-history gitleaks clean |
| AC-0002 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Prod boot fails on placeholder webhook secret / TOTP-off |
| AC-0003 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Prometheus requires platform admin |
| AC-0004 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Forgot-password E2E (request→reset→login, sessions revoked) |
| AC-0005 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Auth burst → 429 in test |
| AC-0006 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Timezone create/update round-trip via API + DTO field present |
| AC-0007 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Release builds crash on localhost API base (guard) and technician release has no cleartext |
| AC-0008 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | CI: `mvn -B verify` + all 3 Flutter suites green, zero `localhost:3306` in tests |
| AC-0009 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Legacy freeze markers + feature-flag honesty done; zero legacy deletions |
| AC-0010 | N. Acceptance criteria | DEFERRED_BY_APPROVED_DECISION | M0-01, M0-02, M0-03, M0-04, M0-05, M0-06, M0-07, M0-08, M0-09, M0-10 | Coverage artifact published |
| AC-0011 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Platform app rejects non-platform sessions (test) |
| AC-0012 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Org roles reach workshop shell; technician/platform sessions still rejected there |
| AC-0013 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Multi-org user: select org→branch works, branch switch swaps token + caches with zero stale data (test) |
| AC-0014 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Single-branch user login flow byte-identical UX, token gains oid/scope only |
| AC-0015 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Backfill report reviewed; every workshop has exactly 1 org; slugs unique |
| AC-0016 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Technician creates job online and offline end-to-end; replay order + idempotency proven; suspended-org replay retained (decision #9 test) |
| AC-0017 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Rate limit 20/h enforced (config override test) |
| AC-0018 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Upload limits aligned (decision #10 values live in prod profile; 15MB/20MB uploads pass) |
| AC-0019 | N. Acceptance criteria | SUPERSEDED | M1-01, M1-02, M1-03, M1-04, M1-05, M1-06, M1-07, M1-08, M1-09, M1-10, M1-11, M1-12 | Drift v2 upgrade keeps existing queue; sign-out wipes account data |
| AC-0020 | N. Acceptance criteria | VERIFIED_COMPLETE | M0-09 | All suites green in CI (M0-09 harness) |
| AC-0021 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | BILLING/SUPPORT_RO tokens behave per §J matrix (tests) |
| AC-0022 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | Founder OWNER unrestricted; last-owner guard holds |
| AC-0023 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | Audit single-table reads; legacy writes = 0 (counter) |
| AC-0024 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | Hybrid parity tests green; clean-first everywhere |
| AC-0025 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | Status vocabulary frozen + mirror test green |
| AC-0026 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | Legacy jobs endpoint at 410 only post-evidence; workshop binary contains no platform AdminApi methods |
| AC-0027 | N. Acceptance criteria | VERIFIED_COMPLETE | JC-07 | JC-07 admin visibility live |
| AC-0028 | N. Acceptance criteria | VERIFIED_COMPLETE | M2-01, M2-02, M2-03, M2-03A, M2-03B, M2-04, M2-05, M2-06 | No billing logic/tables shipped (M3 boundary held) |
| AC-0029 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Plans seeded (3 tiers, AED, VAT 500bps) |
| AC-0030 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Org gets TRIALING subscription auto at creation |
| AC-0031 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Job meter increments transactionally; offline replay rules proven |
| AC-0032 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Seat limit blocks at boundary, distinct-user counting proven |
| AC-0033 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Invoice lifecycle issue→partial→PAID with sequential numbers + PDF |
| AC-0034 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Dunning emails at grace checkpoints (fake SMTP capture) |
| AC-0035 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Suspension matrix (§L) green incl. public-link readability |
| AC-0036 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | Customer screens view-only; platform BILLING can operate billing without master-data access |
| AC-0037 | N. Acceptance criteria | VERIFIED_COMPLETE | M3-01, M3-02, M3-03, M3-04, M3-05, M3-06, M3-07, M3-08 | No branding fields touched (M4 boundary) |
| AC-0038 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | Every §A site parameterised or explicitly platform-owned (grep `TrueReport` in lib = allowlist only: platform app + tests) |
| AC-0039 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | Branded demo org: web sign-in, workshop shell, technician sign-in, PDF, public page, email all show org brand; unbranded org pixel-identical to today |
| AC-0040 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | Contrast rejections measured |
| AC-0041 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | Legacy-host and subdomain links both resolve (R-3 test) |
| AC-0042 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | AREA_MANAGER/TECHNICIAN cannot edit brand |
| AC-0043 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-01, M4-02, M4-03, M4-04, M4-05, M4-06, M4-07 | Goldens re-baselined with diff review recorded |
| AC-0044 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | SSO (when built): IdP login → scoped JWT; password fallback intact; suspended org denied |
| AC-0045 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | API key lifecycle + scope/branch binding + rate limit proven |
| AC-0046 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | Webhook delivered signed to fixture receiver; retry/dead-letter proven; outbox tx-safety proven |
| AC-0047 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | SMS+WhatsApp send via real provider sandboxes; plan gates + caps proven |
| AC-0048 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | Push reaches technician device token via fake transport; sign-out unregisters |
| AC-0049 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | Gateway stub→live swap behind seam with signature tests |
| AC-0050 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | Q49 checkpoint recorded in 00-decisions |
| AC-0051 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M5-01, M5-02, M5-03, M5-04, M5-05, M5-06, M5-07, M5-08, M5-09 | No billing-rule changes outside gateway card (diff review) |
| AC-0052 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Secret rotation runbook rehearsed (M0 procedure) quarterly |
| AC-0053 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Dependency+image scans in CI (Trivy or equiv.) |
| AC-0054 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Authz matrix tests (M2 §L) green |
| AC-0055 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Rate limits at proxy + app |
| AC-0056 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | TLS config A-rated (proxy) |
| AC-0057 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Backups encrypted + restore drill record |
| AC-0058 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Error pages leak nothing (`application.yml:9-10` already) |
| AC-0059 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Public-report rate limiter + token entropy review |
| AC-0060 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Pen-test scope doc: auth, tenancy isolation, file upload, public links, webhooks, API keys — rules of engagement + test tenants |
| AC-0061 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | PDPL/GDPR: DPA template, subprocessor list (host, SMTP, translator, payment), breach runbook (72h notification path) |
| AC-0062 | J. Security checklist (pen-test readiness pack) | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Break-glass OWNER procedure (M2 appendix) tested |
| AC-0063 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M4-04 | Wildcard TLS on staging+prod; subdomain host serves branded app (M4-04 unblocked) |
| AC-0064 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Nightly encrypted backup + timed restore drill recorded (≤RTO 4h) |
| AC-0065 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Staging auto-deploy from same artifacts; prod promotion manual one-step |
| AC-0066 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Dashboards+alerts firing on seeded faults in staging |
| AC-0067 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Two-instance lease test passes (or documented single-instance constraint with alert) |
| AC-0068 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Export/delete per-org proven incl. isolation |
| AC-0069 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Legacy drops only with evidence artifacts attached |
| AC-0070 | N. Acceptance criteria | BLOCKED_BY_EXTERNAL_DEPENDENCY | M6-01, M6-02, M6-03, M6-04, M6-05, M6-06, M6-07, M6-08, M6-09, M6-10, M6-11, M6-12 | Pen-test pack complete; scan findings triaged |
| AC-0071 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Stranger can sign up → verify → trial org → wizard → first job, zero staff touch |
| AC-0072 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Abuse controls proven (limits/disposable/neutral responses) |
| AC-0073 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Pricing page mirrors DB plans with VAT labelling |
| AC-0074 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Legal pages live with version dates; DPA + subprocessor list published |
| AC-0075 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Demo org present, labelled, refreshed, meter-exempt |
| AC-0076 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Support mailbox monitored; first-response target published |
| AC-0077 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | M7-01, M7-02, M7-03, M7-04, M7-05, M7-06, M7-07, M7-08 | Funnel metrics queryable (signup→trial→paid) |
| AC-0078 | N. Acceptance criteria | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | M6-01 | Pilot gate checklist (Part 5 §4 preconditions + M6-01/02) signed |
| AC-0079 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | One completed inspection → one primary PDF per version+language by default |
| AC-0080 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | New category/item/discipline renders with zero renderer changes (fixture proof) |
| AC-0081 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | Multi-field/multi-point measurements render per record (alignment + battery fixtures) |
| AC-0082 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | DOCUMENT evidence accessible to authorized roles; customer visibility explicit, default hidden |
| AC-0083 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | Mandatory per-item documents validate; optional never block |
| AC-0084 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | Historical reports/links/PDFs unchanged and reachable |
| AC-0085 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | Duplicate generation eliminated (one render per version+language; counters prove it) |
| AC-0086 | 9. Acceptance criteria (brief §12, verbatim checklist) | PARTIALLY_IMPLEMENTED | R0-01, R1-01, R2-01, R2-02, R3-01, R4-01, R5-01 | Branding + multilingual + RTL goldens green (M4/L6 suites include report fixtures) |
| AC-0087 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Q01 row-count check: confirm zero prod/customer data in DB / Founder + dev / |
| AC-0088 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0089 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Accountant: UAE VAT tax-invoice rules (TRN display, numbering, retention) / Founder/accountant / |
| AC-0090 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0091 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Lawyer: Terms/Privacy/DPA/PDPL + backup-residual disclosure (M6 checklist #5) / Founder/counsel / |
| AC-0092 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0093 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Payment gateway choice + AED support verification (Q79/Q75 tiers) / Founder / |
| AC-0094 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0095 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / SMS sender-ID registration (UAE) + WhatsApp Business approval / Founder / |
| AC-0096 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO (weeks) / |
| AC-0097 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Apple Developer + APNs keys; Firebase project / Founder / |
| AC-0098 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO (weeks) / |
| AC-0099 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / DNS: wildcard-capable provider + `*.{domain}` records (Q86) / Founder/ops / |
| AC-0100 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0101 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Off-host backup target + encryption-key custody (Q90) / Founder/ops / |
| AC-0102 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0103 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Pricing research: competitor check vs proposed AED tiers (Q75/D4) / Founder / |
| AC-0104 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0105 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | / Restore owner named (who restores when founder unreachable, M6 checklist #4) / Founder / |
| AC-0106 | 2. Founder-only items with long lead times (start NOW, in parallel) | FOUNDER_ACTION | - | TODO / |
| AC-0107 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Availability rule single source and tested per scope |
| AC-0108 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Platform path enforces published-item+inclusion like workshop |
| AC-0109 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | One shared editor used by both apps with backend capabilities |
| AC-0110 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Clone independent + provenance |
| AC-0111 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Stages optional, acyclic, safety-gated, no hardcoded discipline names |
| AC-0112 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Blocked road test never appears passed |
| AC-0113 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Governance per founder decision recorded |
| AC-0114 | N. Acceptance criteria | VERIFIED_COMPLETE | M1-12 | Snapshot immutability verified with M1-12 |
| AC-0115 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Retirement impact shown, historical versions intact |
| AC-0116 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | Self-service only manager-enabled, assigned branch only |
| AC-0117 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | No duplicate cards with M/L/O/C/JC/T/R (cross-refs listed) |
| AC-0118 | N. Acceptance criteria | PARTIALLY_IMPLEMENTED | TPL0-01, TPL1-01, TPL1-02, TPL2-01, TPL2-02, TPL3-01, TPL3-02, TPL4-01, TPL4-02, TPL5-01, TPL6-01, TPL7-01 | All brief §25 test rows pass. |
| AC-0119 | GO-LIVE gate | GATE_PENDING | - | S1 No secrets in repo/history (gitleaks full-history clean post-purge) - owner D - evidence: **Pending:** history purge deferred (2026-12-15 exception, `00-deci |
| AC-0120 | GO-LIVE gate | GATE_DONE | - | S2 Prod boot fails on placeholder secrets; prometheus authenticated-only - owner D - evidence: DONE: `ProductionSafetyGuardTest` 10/10 (placeholder secrets refu |
| AC-0121 | GO-LIVE gate | GATE_DONE | - | S3 Auth rate limiting + account lockout enforced; XFF not trusted by default - owner D - evidence: DONE: `AuthRateLimitFilterTest` 10/10, `ClientIpResolverTest` |
| AC-0122 | GO-LIVE gate | GATE_PENDING | - | S4 Pen-test completed, criticals/highs fixed (M6-11 pack) - owner D+L - evidence: **Pack done, engagement pending:** `docs/qa/m6-11/PEN-TEST-READINESS.md` + `SE |
| AC-0123 | GO-LIVE gate | GATE_PARTIAL | - | S5 TLS everywhere (wildcard cert), HSTS, proxy body limit ≥50MB - owner D - evidence: **Config done, deployment pending:** `deploy/proxy/Caddyfile` (HTTPS 308,  |
| AC-0124 | GO-LIVE gate | GATE_PENDING | - | S6 Break-glass OWNER recovery drilled (M2 appendix) - owner F+D - evidence: **Pending:** documented only (M2 FIXES.3); no drill yet |
| AC-0125 | GO-LIVE gate | GATE_DONE | - | T1 Cross-branch/cross-org probes → neutral 404 (isolation suite green) - owner D - evidence: DONE: cross-tenant assertions in `OrgBrandingApiIntegrationTest` (f |
| AC-0126 | GO-LIVE gate | GATE_DONE | - | T2 Branch switch shows zero stale data (providers + Drift + router state) - owner D - evidence: DONE: `client/apps/workshop_admin_app/test/tenant_switch_test.da |
| AC-0127 | GO-LIVE gate | GATE_DONE | - | T3 AREA_MANAGER sees only assigned branches (client + server) - owner D - evidence: DONE: server filtering `JwtV2ScopeIntegrationTest` 8/8 (M1-03 accessible bra |
| AC-0128 | GO-LIVE gate | GATE_DONE | - | T4 Platform guard: non-platform sessions rejected in platform app - owner D - evidence: DONE: `platform_guard_test.dart` 4/4 + router widget test (workshop sess |
| AC-0129 | GO-LIVE gate | GATE_PENDING | - | B1 Plans seeded (founder-confirmed AED tiers, Q75); VAT math fixtures pass - owner F+D - evidence: **Tiers pending founder (Q75).** VAT math already proven: `In |
| AC-0130 | GO-LIVE gate | GATE_DONE | - | B2 Suspension matrix (decision #9): new jobs/publish/users blocked, links readable, login works - owner D - evidence: DONE: `SuspensionSweepTest` 10/10, `Suspen |
| AC-0131 | GO-LIVE gate | GATE_PENDING | - | B3 First real invoice issued with accountant-confirmed tax format - owner F+L - evidence: **Pending:** no real invoice issued; format confirmation is accountant |
| AC-0132 | GO-LIVE gate | GATE_PARTIAL | - | B4 Dunning emails proven on staging (fake SMTP capture) - owner D - evidence: **Scheduler done, staging pending:** `DunningSchedulerTest` 13/13, `DunningSchedul |
| AC-0133 | GO-LIVE gate | GATE_PARTIAL | - | W1 Branded demo org renders brand in sign-in/shell/PDF/email/public page - owner D - evidence: **Per-surface code proven, demo branding pending:** `BrandedRepor |
| AC-0134 | GO-LIVE gate | GATE_DONE | - | W2 Unbranded org pixel-identical to pre-M4 goldens - owner D - evidence: DONE: M4-07 golden re-baseline compared every suite clean with zero goldens changed; `B |
| AC-0135 | GO-LIVE gate | GATE_PENDING | - | W3 Legacy-host links + QR codes still resolve after subdomain launch (R-3) - owner D - evidence: **Pending:** needs the subdomain deployment (M6-01 ops) |
| AC-0136 | GO-LIVE gate | GATE_DONE | - | LC1 Static UI text is bundled ARB per app; no runtime manifest/bundle fetch (offline-first) - owner D - evidence: Per-app boot proofs with a throwing fetcher an |
| AC-0137 | GO-LIVE gate | GATE_DONE | - | LC2 English fallback for a missing locale key, never blank - owner D - evidence: `client/packages/l10n/test/arb_fallback_test.dart:26`; `client/packages/l10n/te |
| AC-0138 | GO-LIVE gate | GATE_DONE | - | LC3 Exactly 4 UI locales (en/ar/es/fr, no de) from one shared constant - owner D - evidence: `client/packages/l10n/test/bundled_locale_test.dart:33`; de-exclude |
| AC-0139 | GO-LIVE gate | GATE_DONE | - | LC4 Arabic RTL layout verified - owner D - evidence: 55 `*_rtl.png` goldens (platform 19, workshop 19, technician 17) + ar RTL assertions in each app's bundled  |
| AC-0140 | GO-LIVE gate | GATE_DONE | - | LC5 Report language is an explicit parameter independent of UI language - owner D - evidence: `server/…/reports/PublicReportCompletionTest.java:295` (es chrome  |
| AC-0141 | GO-LIVE gate | GATE_DONE | - | LC6 Tenant language subset/default isolated per organisation - owner D - evidence: `server/…/localization/OrganisationLanguageIntegrationTest.java:185`; client  |
| AC-0142 | GO-LIVE gate | GATE_DONE | - | LC7 Legacy localization system removed (no parallel permanent system) - owner D - evidence: `docs/qa/loc-simplification/L5-01-REPORT.md` (grep-zero + suites gre |
| AC-0143 | GO-LIVE gate | GATE_DONE | - | LC8 Rollback = `pre-loc-simplification` tag + `exports/l5-final` - owner D - evidence: `docs/qa/loc-simplification/L6-READINESS.md` §4 (restore procedure) + `ex |
| AC-0144 | GO-LIVE gate | GATE_PENDING | - | LC9 Playwright journeys on staging - owner D - evidence: **Pending:** M6-03 ships the staging overlay, but no staging host/DNS exists yet (ops) — harness `tools |
| AC-0145 | GO-LIVE gate | GATE_PENDING | - | O1 Nightly encrypted backup running ≥14 consecutive days - owner D - evidence: **Pending:** mechanism shipped (M6-02: `deploy/backup/backup.sh`, `BackupCryptoTe |
| AC-0146 | GO-LIVE gate | GATE_PARTIAL | - | O2 Restore drill timed ≤ RTO 4h, recorded, by named restore owner - owner F+D - evidence: **Tooling done, recorded drill pending:** `deploy/backup/restore-drill |
| AC-0147 | GO-LIVE gate | GATE_PENDING | - | O3 Staging = prod artifacts (pipeline), promotion rehearsed - owner D - evidence: **Pending:** staging overlay M6-03 + digest promotion M6-04 shipped (`deploy/p |
| AC-0148 | GO-LIVE gate | GATE_PARTIAL | - | O4 Dashboards live (jobs funnel, delivery, storage, auth); alerts fire on seeded faults - owner D - evidence: **Config done, deployment pending:** `deploy/obser |
| AC-0149 | GO-LIVE gate | GATE_PENDING | - | O5 Error tracking capturing client+server sample error; uptime checks green 7d - owner D - evidence: **Pending:** M6-08 seam shipped (`ErrorTrackingService`, Se |
| AC-0150 | GO-LIVE gate | GATE_PENDING | - | L1 Terms/Privacy/DPA/subprocessors published, version-dated (accountant-reviewed invoice format) - owner F+L - evidence: **Templates only:** `marketing/terms.ht |
| AC-0151 | GO-LIVE gate | GATE_PENDING | - | L2 Backup-residual disclosure in Terms (M6 checklist #5) - owner F - evidence: **Pending** founder/legal |
| AC-0152 | GO-LIVE gate | GATE_PARTIAL | - | L3 Pricing page = DB plans, AED excl. VAT labelled; competitor check done (Q75) - owner F - evidence: **Page done, founder checks pending:** `marketing/pricing. |
| AC-0153 | GO-LIVE gate | GATE_PENDING | - | P1 support@ mailbox monitored; published response target met in pilot - owner F - evidence: **Pending:** `marketing/support.html` + `docs/SUPPORT.md` published  |
| AC-0154 | GO-LIVE gate | GATE_PARTIAL | - | P2 Help centre live; in-app support links work - owner D - evidence: **Content + app done, deployment pending:** `marketing/help.html` + 6 articles (M7-06), wor |
| AC-0155 | GO-LIVE gate | GATE_PENDING | - | R1 Previous-release rollback rehearsed on staging (image digest + config) - owner D - evidence: **Pending:** `deploy/promote.ps1 -Rollback` shipped (M6-04); no  |
| AC-0156 | GO-LIVE gate | GATE_PENDING | - | R2 DB restore path rehearsed (O2 covers); Flyway expand-phase separations verified - owner D - evidence: **Expand/enforce verified in the migration history** (e |