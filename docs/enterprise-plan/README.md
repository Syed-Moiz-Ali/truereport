Status: DRAFT, last updated 2026-12-16

# Enterprise Plan — TrueReport → Multi-Tenant SaaS

## Purpose of this folder

This folder is the single engineering blueprint for converting TrueReport
(vehicle-inspection platform for partner workshops) into a sellable
enterprise multi-tenant SaaS product with subscriptions and white-labelling.

It exists so future sessions and coding agents can implement the plan
**without asking questions or guessing**: business decisions are recorded in
`00-decisions.md`, each module is specced to task-card level in its own file,
and everything not yet verifiable is parked in `open-questions.md`.

Source of truth for *what the code is today* remains the repo itself
(citations throughout). This folder records *what to build, in what order,
and under which fixed decisions*.

## Rule for agents (read this first)

> **Agents: read CLAUDE.md, then this README, then ONLY the one module file
> for your task card.** Do not read other module files "for context", do not
> re-decide recorded decisions, and do not invent answers to open questions —
> if your card touches an item in `open-questions.md`, stop and report it.

(`CLAUDE.md` is at the repo root — saved by the 2026-12-15 M0-SYNC.)

## Module list

| Module | File | Scope | Status |
|---|---|---|---|
| M0 | `M0-stabilize-secure.md` | Phase 0: secrets/rotation, hardening, hermetic CI, legacy freeze | specced |
| M1 | `M1-organisation-tenancy.md` | Phase 1: Organisation→Workshop model, JWT v2, two-level switch, org storage prefixes, org lifecycle | specced |
| M2 | `M2-permissions-console.md` | Phase 2: permission model (6 roles), platform console orgs-first, area-manager branch assignments, invitations revived | specced |
| M3 | `M3-billing.md` | Phase 3: plans/subscriptions on Organisation, hybrid meters (seats+jobs), manual invoicing + gateway seam, UAE AED+VAT | specced |
| M4 | `M4-white-label.md` | Phase 4: org-owned brand profile + inheritance, runtime theming, PDF/email/public-page parameterisation, org subdomain | specced |
| M5 | `M5-enterprise.md` | Phase 5: OIDC SSO per org, API keys + outbound webhooks, real SMS/WhatsApp/push providers | specced |
| M6 | `M6-scale-ops.md` | Phase 6: backups/restore drills, staging, error tracking/alerts, queue/rate-limit externalisation, pen-test readiness | specced |
| M7 | `M7-go-to-market.md` | Phase 7: self-signup (org + first branch atomic), landing/pricing site, demo org, docs/legal/support readiness | specced |

Status legend: "specced" = full A–O blueprint delivered and saved (all
files above exist). This column tracks specification status only —
implementation status lives in `PROGRESS.md`, not here.

Migration numbering (2026-12-15 sync): repo max is
`V159__german_language_to_setup.sql`, next free is V160. Every V159–V182
number proposed in the module specs is a proposal to renumber at
implementation start (AGENT-PLAYBOOK §c); see `PROGRESS.md`.

## Build order

```
M0 Stabilize & secure            (first; nothing else is safe without it)
M1 Organisation -> Workshop      (tenant model, JWT v2, switch flow)
M2 Permissions + platform console
M3 Billing (on Organisation)
M4 White-label (brand owned by Organisation, inherited by branches)
M5 Enterprise features           (SSO, API keys/webhooks, SMS/WhatsApp/push)
M6 Scale, security, monitoring   (continuous from M0)
M7 Go-to-market                  (signup provisioning, pricing site, demo tenant)
```

Dependencies that matter most: M1 before M2/M3/M4 (org is the billing and
branding owner); M0 before everything (secrets, hermetic tests); legacy
deletion only after hybrid splits + prod checks (see `00-decisions.md`).

## How this folder is maintained

- One module delivered in chat per "go"; then saved as `M<n>-<name>.md`
  (only that new file), README status updated, new UNCLEAR items appended
  to `open-questions.md`.
- Nothing outside `docs/enterprise-plan/` is created or edited by planning
  sessions. No code changes, no commits from planning.
- Decisions change only via a new entry in `00-decisions.md` (marked
  superseding, with date) — never by silently editing a module spec.

## Agent rule (updated 2026-12-10)

> **Read CLAUDE.md, then README.md, then ONLY the logic-spec file and module
> file relevant to your task card. Never rely on chat history.**

## File inventory update (2026-12-10)

| File | Contents | Status |
|---|---|---|
| `00-decisions.md` | Founder + architect decisions (ADR-1 v2, ADR-2/3/4, roles, JWT v2) | DRAFT |
| `M0-stabilize-secure.md` | Module M0 blueprint A–O + CORRECTIONS FROM LOGIC SPEC appendix | DONE (specced) |
| `logic-spec-technician-app.md` | Step 3A technician: §§1–8 + T-G1..T-G10 (+corrections banner) | DONE (specced) |
| `logic-spec-workshop-admin-app.md` | Part 2b workshop admin: §§1–8 + W-G1..W-G11 + T-G3/T-G8/T-G9 resolutions | DONE (specced) |
| `logic-spec-platform-admin-app.md` | Part 2c platform admin: §§1–8 + org fit + P-G1..P-G10 + M0 corrections | DONE (specced) |
| `logic-spec-backend.md` | Part 2d backend per module + B-G1..B-G13 | DONE (specced) |
| `ui-audit-and-feasibility.md` | Part 1 UI audit + Part 2 feasibility verdicts (no-new-app) | DONE (specced) |
| `verification-pass.md` | Steps 1–2 re-verification (CONFIRMED/CORRECTED) + UNCLEAR resolutions | DONE (specced) |
| `hierarchy-and-roles.md` | Confirmed hierarchy + 6 roles + open platform sub-role decision | DRAFT |
| `issue-register.md` | Consolidated issue table (T/W/P/B/E rows, severity-sorted) | DRAFT |
| `open-questions.md` | All UNCLEAR/NOT VERIFIABLE items with blocking cards | DRAFT (living) |

Module status (unchanged): **M0 = DONE (specced)** (now incl. corrections
appendix); **M1–M7 = PENDING** specifications. Logic specs above are inputs
to M1–M7, not substitutes for them. Next parts (2e cross-cutting maps, 3B
pre-mortem, Step 4 register consolidation, readiness checklist) will be saved
as new files here on delivery, per the standing rule.

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed.** Not enforced, no enrol/verify/
recovery UI; server TOTP dormant (flag off), removal optional later.
Superseded everywhere: W-G1, P-G2, M0 rule G7, M0-08 TOTP scope, the
`ADMIN_TOTP_REQUIRED` flip (M0-03/§0.2), and the proposed TOTP guard test.
Kept: password policy, lockout, M0-07 rate limiter (XFF fix), forgot-password,
placeholder-secret guard tests, iOS plist card, reconnect-sync tests.
Module statuses unchanged (M0 DONE specced as corrected; M1–M7 PENDING).
Open item Q49 records the optional future re-evaluation for PLATFORM_ADMIN.

## Status update (2026-12-10, Part 2e saved)

| File | Status |
|---|---|
| `cross-cutting-maps.md` | DONE (specced) — Part 2e: state diagram, authz matrices, data-flow, hardcoded values, ORG IMPACT |
| `logic-spec-technician-app.md` | DONE (specced) + NO-2FA appendix |
| All other files | unchanged this round except appends noted above |

Next parts (3B pre-mortem, Part 4 register rewrite, Part 5 readiness) follow
on founder “go”, each saved as a new file here with status updates appended.

## Status update (2026-12-10, Part 3B saved)

| File | Status |
|---|---|
| `pre-mortem.md` | DONE (specced) — Part 3B pre-mortem incl. X-G3/X-G4/X-G1 resolutions |
| `00-decisions.md`, `issue-register.md` | Appended: suspension semantics (#9) + upload-limit values (#10) |
| `cross-cutting-maps.md` | DONE (specced) — Part 2e (previous round) |

Next: Part 4 (issue-register.md rewrite incl. 3B issues, superseded-2FA section)

## Status update (2026-12-10, M2 specification saved)

| File | Status |
|---|---|
| `M2-permissions-console.md` | DONE (specced) — A–O, cards M2-01..M2-05 + JC-07, Flyway V167–V169 proposed |
| `technician-job-creation.md` | Appended: founder confirmations (suspended replay, consent, 20/h limit, template prefetch) |
| `00-decisions.md`, `issue-register.md` | Appended: same confirmations; J-08/J-09 closed |
| Logic specs / hierarchy / cross-cutting maps | Appended one-line SUPERSEDED notes at stale statements |

Next on founder “go”: **M3 specification** (billing). M2 boundary held:
no billing logic in M2.

## Status update (2026-12-10, Parts 4–5 saved)

| File | Status |
|---|---|
| `issue-register.md` | REWRITTEN (Part 4) — all T/W/P/B/X/R/E issues + Superseded (2FA) section |
| `readiness-and-plan-corrections.md` | DONE — readiness checklist, corrections, open founder decisions D1–D8, GO/NO-GO |
| `pre-mortem.md`, `cross-cutting-maps.md` | DONE (specced) — Parts 3B / 2e (previous rounds) |
| `M4-white-label.md` | DONE (specced) — A–O, cards M4-01..M4-07, Flyway V174 proposed; every E-01 brand site inventoried |
| `M3-billing.md` | Appended FIXES (G.4 decided, overage hard-block, founder pre-launch checklist, trial-abuse→M7 note) |

Next on founder go: **M5 specification** (enterprise features).

Verdict recorded in Part 5: **GO for M1 spec now; conditional GO for M1
implementation after M0 preconditions 1–3** (secrets, hermetic CI, freeze).
NO-2FA decision appendices present in all listed files; verification-pass and
ui-audit files intentionally left as historical records.

## Status update (2026-12-10, M1 specification saved)

| File | Status |
|---|---|
| `M1-organisation-tenancy.md` | DONE (specced) — A–O, cards M1-01..M1-11 + JC-01..JC-06, Flyway V160–V166 proposed (V159 clash with M0 noted) |
| `technician-job-creation.md`, `00-decisions.md`, `issue-register.md` | Appended: founder confirmations (suspended replay, consent, 20/h limit, template prefetch); J-08/J-09 closed |
| Logic specs + hierarchy + cross-cutting maps | Appended one-line SUPERSEDED notes at stale statements |

GO/NO-GO unchanged: M1 implementation gated on readiness preconditions 1–3
(M0 secrets, hermetic CI, legacy freeze). Next on founder “go”: **M2 spec**
(permissions, platform sub-roles, hybrid splits).

## Status update (2026-12-10, technician job creation research+design saved)

| File | Status |
|---|---|
| `technician-job-creation.md` | DONE — research (no tech create exists today) + design JC-01..JC-08, decisions D-J1..D-J5 |
| 10 plan files + `issue-register.md` (J-01..J-10) | Appended DECISION CHANGE sections; M0 unaffected except test note |
| `M2-permissions-console.md` | DONE (specced) — A–O, cards M2-01..M2-05 + JC-07, Flyway V167–V169 proposed; fixes appendix (G.5 decision, V169 entity-read pre-task, OWNER break-glass, JC-07 branch-admin-only) |
| `M3-billing.md` | DONE (specced) — A–O, cards M3-01..M3-08, Flyway V170–V173 proposed, proposed AED price table (founder-confirm Q75) |
| `M4-white-label.md` | Appended notes: logo-serving decision (Q81), wildcard DNS/TLS+proxy precondition for M4-04 → M6 (Q86), recorded limitations |
| `M5-enterprise.md` | DONE (specced) — A–O, cards M5-01..M5-09, Flyway V175–V179 proposed; outbox correction (no writers exist — M5 builds them) |
| `M6-scale-ops.md` | DONE (specced) — A–O, cards M6-01..M6-12, Flyway V180+ only-if-needed; wildcard proxy (Q86) card M6-01 gates M4-04 |
| `START-HERE.md` | DONE — pre-flight, founder long-lead checklist, first-session script |
| `AGENT-PLAYBOOK.md` | DONE — reading order, card picking, branches/commits/migrations, hard rules, surprises protocol |
| `CARD-WORKFLOW.md` | DONE — 8-step lifecycle + plan/verification/completion/blocked/scope-change templates |
| `VERIFICATION-GUIDE.md` | DONE — standard checks, per-module extras, evidence rules, rollback proof |
| `PROGRESS.md` | DONE — live tracker, all 78 cards TODO, milestones, session log |
| `GO-LIVE-GATE.md` | DONE — end-to-end gate S/T/B/W/O/L/P/R rows + pilot plan (2–3 orgs, 4 weeks) |
| `SESSION-PROMPTS.md` | DONE — 7 paste-ready prompts (start/resume/verify/review/weekly/drift) |

> **Agent rule (operating system):** Start at START-HERE.md; update PROGRESS.md at the end of every session.
| `M7-go-to-market.md` | DONE (specced) — A–O + §P master build order M0–M7 (42–55 dev-weeks; critical path M0→M1→M2→M3→M7 ≈ 5–7 months elapsed) |
| `M6-scale-ops.md` | Appended: founder checklist (backup target Q90, DNS-01 wildcard, legal retention/PDPL confirm, restore owner, backup-residual disclosure in Terms) |

All modules M0–M7 are now specced. Implementation order and gates: readiness file Part 5 §4.

Next on founder go: **M7 specification** (go-to-market readiness).

Next on founder go: **M6 specification** (scale/security/observability incl. wildcard-TLS proxy card Q86).
| `localization-simplification.md` | APPROVED v2 (2026-12-16) — initiative L0–L6: ARB static UI + kept dynamic content localization; supersedes M1-09 scope; L0-01..L2-03 DONE (static-UI objective complete), L3-01+ blocked on M-chain; M-track UNHALTED at M1-04 per founder 2026-12-16 to unblock L3-01/L4-01 (see `00-decisions.md` 2026-12-16 entries, L-D1..L-D5) |

Next on founder go: **M4 specification** (white-label).

Next on founder “go”: **M1 specification** (Organisation/Tenancy + JWT v2, incl. JC-01..JC-06).
and Part 5 (readiness + plan corrections + go/no-go), on founder “go”.
| `templates-redesign.md` | PROPOSED (2026-12-16) - Templates initiative TPL0-TPL7 (12 cards TPL0-01..TPL7-01 PROPOSED in PROGRESS.md); TPL-00 placeholder superseded by TPL0-01; governance Q139 open |
