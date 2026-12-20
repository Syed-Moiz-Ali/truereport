# 13 — Commercial SaaS Readiness

*HEAD `d844a814` · documentary + code-structure assessment; runtime billing flows BLOCKED.*

## Present in the product (code-verified structure)

- Plans, subscriptions, invoices, invoice lines/sequences, payment records, usage counters, entitlement service, suspension sweep, dunning/rollover scheduler, billing console (platform) and read-only customer billing screens (workshop).
- Organisation model with memberships, branches and permissions; self-signup with email verification; onboarding wizard; demo org; marketing site; support process; legal/help templates; push and webhook infrastructure; white-label branding (M4 complete per tracker); SSO config surfaces.

## Gaps against the commercial brief

| ID | Class | Gap | Evidence / justification |
|---|---|---|---|
| CS-01 | **Essential for first paying customer** | Payment gateway go-live is a seam only; vendor not chosen (Q79). Invoicing is manual. | No customer can actually pay online today. |
| CS-02 | **Essential for first paying customer** | Data-rights operator console missing (export/delete API exists; M6-09 notes the console UI is a follow-up) | GDPR-style requests need an operator surface. |
| CS-03 | Essential for launch | Real staging environment + restore drill executed | `deploy/docker-compose.staging.yml` exists; no evidence the restore drill ran in this session. |
| CS-04 | Essential for launch | Independent penetration test | M6-11 readiness pack ≠ pen test; none conducted. |
| CS-05 | Essential for launch | Dependency-vulnerability scanning evidence | Not run in this audit. |
| CS-06 | Useful | Customer support tooling beyond a documented mailbox process | |
| CS-07 | Useful | Pricing page served live from DB plans (M7-05 status to verify) | |
| CS-08 | Useful | Data export self-service for customers | |
| CS-09 | Not needed yet | Hardware/OBD integration | Manual entry works; a separate product bet. |

## Time-to-onboard assessment

The org model plus signup/onboarding wizard means a new organisation can, in principle, be created without developer intervention. **Actual time-to-first-inspection is UNVERIFIED** because FLOW 01 could not be executed. Based on configuration depth (categories → items → fields → bands → evidence → translations → template → publish gates), a new tenant will realistically need guided onboarding and a starter template pack; the demo org and platform template scope exist for exactly that.

## Efficiency and maintainability

Three large Flutter apps (117k lib lines total) plus a 575-file backend and 132 tables is a substantial maintenance surface for a small team. The strongest cost controls are the shared packages and repo gates; the weakest are the duplicated template builders and the cross-cutting localization pipeline history.

## Verdict

**NOT READY for the first paying customer.** The commercial scaffolding is impressively complete, but online payment, a data-rights console, a real staging/restore proof, an independent pen test, and runtime verification of the core flows are all outstanding. The product can be demonstrated and piloted manually; it cannot yet collect money by itself.
