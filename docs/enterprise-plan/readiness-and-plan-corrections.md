Status: DRAFT, last updated 2026-12-10

# PART 5 — Readiness checklist, plan corrections, decisions, GO/NO-GO

## 1. Readiness checklist per app/module

"Understood" = logic spec exists with file:line evidence for boot, features,
state, sync where applicable. "Missing" = what a builder still must read/decide.

| App / module | Understood? | Still missing |
|---|---|---|
| technician_app | **Yes** (logic-spec-technician-app.md) | Exact builders for some screens; connectivity auto-sync resolved; iOS device verification (T-G8) |
| workshop_admin_app | **Yes** (logic-spec-workshop-admin-app.md) | Per-form validation copy; PDF saver mechanics; pubspec/permissions re-read |
| platform_admin_app | **Yes** (logic-spec-platform-admin-app.md) | Releases screen location; go-live client wiring; transferUser canonical client (P-G9/P-G8) |
| backend: identity | **Yes** | Legacy audit writer inventory per event type |
| backend: tenancy | **Yes** (thin: one service) | Org creation placement (M1 will move/add) |
| backend: jobs | **Yes** | Decline/acknowledge resolved this pass; publication-storage exact schema (Q53) |
| backend: technician + media | **Yes** | Server evidence-size enforcement values vs client mirror (X-G1 decision recorded; code alignment in M1-08) |
| backend: templates | **Partial** | Scope-rule query lines not re-read this pass (marked UNCLEAR in spec) |
| backend: masterdata | **Yes** (hybrid split designed) | `LegacyMasterContentSource` callers (Q35) |
| backend: reports | **Partial** | `setPdfDownload` full method; generation trigger for clean path fully traced? (M2-03 discovery) |
| backend: delivery | **Yes** | Provider webhook payload variants per provider (only Fake/SMTP exist) |
| backend: localization | **Yes** | Language go-live client wiring (Q31) |
| backend: uimessages / reference / documents / governance / seed | **Yes** (thin modules, controller-level) | Releases UI (Q31) |
| backend: audit | **Partial** | Per-event writer mapping (which events go to which table today) |
| backend: shared (security/storage/crypto/retention) | **Yes** | Outbox writers inventory (Q33); flyway Java discovery runtime proof (Q27, M0-09 test) |

## 2. Plan corrections (tellings — files NOT edited by this pass except appends already made)

**README.md**
- Add `cross-cutting-maps.md`, `pre-mortem.md`, `readiness-and-plan-corrections.md`,
  `hierarchy-and-roles.md`, `logic-spec-*.md`, `ui-audit-and-feasibility.md`,
  `verification-pass.md` to the file inventory (appendix already partially done —
  consolidate into the main table next edit round).
- Module status remains: M0 DONE (specced, as corrected), M1–M7 PENDING specs.

**00-decisions.md**
- Decisions #1–#10 now recorded (incl. #9 suspension, #10 upload limits). Add one
  line cross-ref: "2FA: see DECISION CHANGE appendices (dormant, flag off)".

**M0-stabilize-secure.md**
- §G rule 7 and §0.2 TOTP flip: REMOVED (NO-2FA appendix already states this —
  next edit round should strike through in-body rather than rely on appendix).
- M0-08 scope: remove all TOTP work; add iOS plist sub-card + reconnect-sync tests.
- M0-07: XFF rule (remoteAddr default) — already in appendix; promote to body.
- M0-03: guard tests scoped to placeholder secrets only (E-04).

**Mandatory content for M1..M7 files (each, same A–O template as M0):**
M1: org schema (expand/backfill/enforce Flyway numbers), CurrentUser v2 + JWT v2
claims, select-flow endpoints, switch protocol + provider keying, router guard
extractions (pure functions), offline schema v2, atomic org creation, storage
prefixes + upload-limit alignment (decision #10 values), index card from Q58.
M2: platform_role enum + matcher split, permission matrix implementation,
hybrid splits (ReportService/PublicReportService/MasterContentService),
audit unification, status vocabulary freeze (X-G2/X-G3/X-G4 documented),
legacy endpoint retirement evidence requirements.
M3: plan catalogue (AED tiers per Q46 founder input), meter counters design,
suspension enforcement points (decision #9), manual invoicing + gateway seam,
dunning/grace, customer view-only plan/usage endpoints.
M4: brand profile schema/inheritance, theming parameterisation of every
hardcoded site (E-01 list), PDF/email/public-page templates, subdomain
resolution + legacy-host dual-resolve (R-3), settings split.
M5: OIDC per org, API keys (hashed/scoped/rotating), outbound signed webhooks,
real SMS/WhatsApp + push providers (B-G7), Q49 re-evaluation checkpoint.
M6: worker leases (B-G6), backups/restore drills, error tracking/alerts,
staging, pen-test readiness, retention defaults per org.
M7: signup→org+branch provisioning, landing/pricing site, demo org, legal/DPA
pages, support process. Each module file must also carry: task cards (~1 dev-day),
acceptance checklist, rollout/rollback, and an UNCLEAR appendix feeding
`open-questions.md`.

## 3. Founder decisions still open

| # | Decision | Options | Recommended default |
|---|---|---|---|
| D1 | Platform sub-roles | (a) Single PLATFORM_ADMIN forever (b) OWNER/BILLING/SUPPORT_RO in M2 (c) defer to M5 | **(b) plan-for in M2** — founder=OWNER; BILLING gets billing+org-status only; SUPPORT_RO GET-only. Cheap now, expensive after M3 |
| D2 | Seat meter definition (Q44) | (a) ACTIVE users only (b) ACTIVE + pending invitations (c) all created users | **(a) ACTIVE only** — matches session semantics; invitations metered separately if abused |
| D3 | Cross-branch technician assignment (Q45) | (a) No (v1) (b) Yes — tech can work jobs in any org branch | **(a) No for v1** — matches per-branch history decision; revisit post-pilot |
| D4 | AED tier numbers (Q46) | (a) Entry ~AED 149/mo (b) ~AED 299 (c) custom per-sale quotes only | **(a) with seat/job allowances set in M3 spec** — mid-market positioning per decision #6 |
| D5 | Org slug editability (Q47) | (a) Immutable after first public link (b) editable with redirects (c) freely editable | **(a)** — links/QR longevity (R-3) |
| D6 | Area-manager billing visibility | (a) No billing screens (b) read-only usage | **(a)** — billing is OWNER/ADMIN only per hierarchy decision |
| D7 | Org vs branch timezone precedence | (a) Branch value wins when set (b) Org always wins | **(a)** — M0 fix persists branch values; org is default for new branches |
| D8 | `verification-pass.md` / `ui-audit-and-feasibility.md` 2FA mentions | (a) Leave as historical record (b) append NO-2FA notes | **(a) per founder instruction this round** — recorded here so future readers know mentions are superseded by decision appendices elsewhere |

Already decided (not open): no prod data (re-verify Q01), UAE AED+VAT,
manual invoicing first, own-server Compose, hybrid meters, mid-market,
2 devs + part-time QA, no deadline, suspension semantics (#9), upload
limits (#10), NO 2FA, subdomain-only v1, no impersonation MVP, per-branch history.

## 4. GO / NO-GO verdict

**GO for writing the M1 specification now. CONDITIONAL GO for M1 implementation,
NO-GO until preconditions 1–3 below are met.** The plan is safe to continue:
logic is understood for all three apps and every backend module (residual
partials are named discovery items inside module specs, not unknowns blocking
design), decisions are recorded, and no item remains "noted without a plan"
(register Part 4 gives every issue an owner, fix, test, card, and blocker).

**Preconditions in order:**
1. **M0-01 + M0-02** — env-only scripts, then secret rotation + history purge
   (no-prod-data simplifies; re-verify Q01 row counts first).
2. **M0-09** — hermetic CI: Testcontainers + `mvn verify` + all-app Flutter
   tests + Flyway Java-discovery proof (Q27) + guard tests for placeholder
   secrets (E-04). *Blocks all M1 coding* (R-7).
3. **M0-10** — legacy freeze markers (annotations/docs only, zero deletions)
   + feature-flag honesty fix.
4. Then M0-03/M0-04 (fail-fast config, prometheus), M0-05 (timezone),
   M0-06/M0-07 (forgot-password, rate limiter with XFF fix), M0-08 (client:
   release guard, iOS plist, **no TOTP work**).
5. **M1 may start implementation** once 1–3 are merged and CI is green;
   M1's own first cards are the platform guard (P-G1) and domain/session v2
   (W-G2/E-02/W-G3) — no org screens before those land.
6. **Pilot gate (separate):** X-G1 upload verification (15MB video + 20MB
   photo through prod profile) and proxy ≥50MB check must pass before any
   pilot tenant touches the system.

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

Readiness impact: technician_app gains a creation surface (form/picker/offline
queue) — logic is understood (admin create path fully read; design JC-01..JC-08
in `technician-job-creation.md`), so readiness is unchanged, scope is not.
Plan corrections: M1 spec must include JC-01..JC-06 (shared creation core,
technician endpoints, toggles, Drift v2 offline jobs, New Job screens);
M2 must include JC-07 (admin visibility/notifications); M3 must include JC-08
(meter + suspension enforcement incl. offline replay rules). Founder decisions
D-J1..D-J5 recorded with defaults in the design file §2.7. GO/NO-GO verdict
unchanged; M0 not affected (see M0 appendix note).
