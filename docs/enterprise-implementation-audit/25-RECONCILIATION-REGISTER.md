# 25 - Reconciliation Register

**Date:** 2026-12-21
**Audit evidence base:** `docs/enterprise-implementation-audit/` at `5f914e2` (the audit's
own HEAD; `main` `d844a814`).
**Scope:** every outstanding finding in registers 20/21 plus every card classified
PARTIALLY_IMPLEMENTED, IMPLEMENTED_BUT_RUNTIME_UNVERIFIED, CONTRADICTS_APPROVED_DECISION
or NOT_IMPLEMENTED (`inventory/classifications.json`).
**Docs only:** this reconciliation changed no production code, migration or approved
decision.

## 1. Authority

This register supersedes the `d844a814` implementation roll-up
(`docs/enterprise-plan/PROGRESS.md` read together with the audit's
`23-ENTERPRISE-COMPLETION-VERDICT.md`) as the completion authority for outstanding
work. The independent audit at `5f914e2` is the evidence base: every status below
comes from its registers 20/21/23/24, its machine-readable classifications, or
repository evidence re-checked for this register. Nothing is accepted from a
developer report alone, and nothing is marked fixed without a commit and a
regression test.

**Orchestrator-verified fact (2026-12-21), included verbatim:**

> on current main, DEC-01 is still outstanding (MasterContentService.java:883 CATEGORY_CODE_REQUIRED; PlatformOptionSetService.java:95,176 requireCode; item_create_page.dart:185 sends stableCode), DEC-02 is still outstanding (AuthService.java:315-349 selectOrganisation/selectWorkshop check only rawOrgAccess/rawBranchAccess, no TECHNICIAN refusal) OFF-01 is still outstanding (offline_database.dart has no cipher; no SQLCipher assessment artifact in docs). No fix commit for any of them exists after the audit (main == audit HEAD for code).

### Independent re-checks performed for this register

All of the following resolved against the working tree at this revision:

- `server/src/main/java/com/truereport/masterdata/MasterContentService.java:883` throws
  `CATEGORY_CODE_REQUIRED`.
- `server/src/main/java/com/truereport/masterdata/config/PlatformOptionSetService.java:95,176`
  call `requireCode` (helper at `:444`).
- `client/apps/platform_admin_app/lib/src/features/master_library/item_create_page.dart:185`
  sends `'stableCode': _codeController.text.trim()`.
- `server/src/main/java/com/truereport/identity/AuthService.java:315-349`:
  `selectOrganisation` (`:315`) checks only `rawOrgAccess` (`:318`); `selectWorkshop`
  (`:342`) checks only `rawBranchAccess` (`:348`); the file contains no
  `TECHNICIAN` refusal (grep: zero `TECHNICIAN` matches).
- `server/src/main/java/com/truereport/identity/api/AuthController.java:130-146` guards
  both select endpoints with `@PreAuthorize("isAuthenticated()")` only.
- `client/apps/technician_app/lib/src/offline/offline_database.dart:73-81`: the
  production DB is opened with `driftDatabase(name: 'truereport_offline', ...)` - no
  cipher, no key. Grep for `SQLCipher|sqlcipher` across `docs/` matches only the
  requirement text (`docs/enterprise-plan/reconciliation-audit.md:65-77,125`) and the
  audit's own findings - no assessment artifact exists.
- No commit after the audit touches those files on any branch: their latest commits
  (`23b78b06`, `ab12115b`, `6fe8e3ad`, `69ecff19`, `4d1f7d08`) are all ancestors of
  `main`, and `git log --all --since=2026-12-19` over them is empty.
- `git diff main..5f914e2e` touches documentation plus one auth-package test file
  (`client/packages/auth/test/sign_out_cleanup_test.dart`); no production code
  differs, so "main == audit HEAD for code" holds.

## 2. Vocabularies and honesty rules

**Reconciled status** (exactly one per row):

| Status | Meaning |
|---|---|
| `ALREADY_FIXED` | Only with a fix commit sha **and** a regression test at this revision |
| `STILL_OUTSTANDING` | The audit's gap is still present (or its evidence still says so) |
| `INCORRECTLY_CLASSIFIED` | Only where repository evidence shows the audit was wrong |
| `INTENTIONALLY_DEFERRED` | An approved decision defers it (decision cited) |
| `BLOCKED_EXTERNAL` | Vendor / ops / legal / deployment dependency (evidence limit applies) |

**Owner type:** `GENUINE_IMPL_WORK`, `FOUNDER_DECISION`, `INFRASTRUCTURE`,
`APPROVED_DEFERRAL`, `EXTERNAL`.

Rules applied: no row is `ALREADY_FIXED` without a commit and a regression test (none
qualifies - no fix landed after the audit); no row is `INCORRECTLY_CLASSIFIED` without
repository evidence (none qualified - every re-check matched the audit); staging/ops/
legal/vendor rows stay `BLOCKED_EXTERNAL`; the shared-DB pollution pair is not counted
as a product failure and skipped migration tests are not counted as passing.

## 3. Register

### 3.1 Approved-decision contradictions

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| DEC-01 | Automatic identifier/code generation for categories, items, option sets/values and legacy master data (founder 2026-12-16) | CONTRADICTS_APPROVED_DECISION (HIGH) | STILL_OUTSTANDING | `server/src/main/java/com/truereport/masterdata/MasterContentService.java:883` (`CATEGORY_CODE_REQUIRED`); `server/src/main/java/com/truereport/masterdata/config/PlatformOptionSetService.java:95,176` (`requireCode`); `client/apps/platform_admin_app/lib/src/features/master_library/item_create_page.dart:185` (sends `stableCode`); `docs/enterprise-implementation-audit/17-FOUNDER-DECISIONS-VERIFICATION.md:44-63` | GENUINE_IMPL_WORK | REC-02 - generate codes server-side, accept absence, hide fields, preserve existing codes; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:139-142`; carries cards C1-01, C3-01, O1-01 |
| DEC-02 | Management-controlled technician assignment: no org/branch switching, one active branch, blocked screen, no fallback | CONTRADICTS_APPROVED_DECISION (HIGH) | STILL_OUTSTANDING | `server/src/main/java/com/truereport/identity/AuthService.java:315-349` (only `rawOrgAccess` `:318` / `rawBranchAccess` `:348`; no TECHNICIAN check); `server/src/main/java/com/truereport/identity/api/AuthController.java:130-146` (`isAuthenticated()` only); `docs/qa/t-simplification/T11-READINESS.md:121-126`; runtime probe `docs/enterprise-implementation-audit/evidence/dec02-runtime-probe.log` (technician select-organisation -> 200/ORG) | GENUINE_IMPL_WORK | REC-01 - refuse TECHNICIAN on both select endpoints (403, stable code), resolve exactly one assignment at login, blocked screen instead of fallback; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:30-33` |

### 3.2 Pilot gate

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| OFF-01 | Offline device data protection: written SQLCipher/file-protection/residual-risk assessment plus rooted-device acceptance test before pilot evidence | PARTIALLY_IMPLEMENTED (HIGH, pilot gate) | STILL_OUTSTANDING | `client/apps/technician_app/lib/src/offline/offline_database.dart:73-81` (no cipher/key); no assessment artifact in `docs/` (grep); requirement `docs/enterprise-plan/reconciliation-audit.md:65-77,125`; `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:10` | GENUINE_IMPL_WORK | REC-03 - assessment + founder decision (SQLCipher vs file protection vs signed residual risk) + rooted-device test; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:55-57`. **Note 2026-12-23:** founder approved option A; SQLCipher + secure-storage key implemented on `feat/rec-03-off-01-sqlcipher` (ledger REC-03), rooted-device acceptance OUTSTANDING (`docs/qa/off-01/ROOTED-DEVICE-TEST-PLAN.md`), web build stays the documented residual |

### 3.3 Partial cards with a defect ID

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| MPI-01 | Measurement points are configuration (schema + editor + snapshot serving) | PARTIALLY_IMPLEMENTED (MED) | STILL_OUTSTANDING | `server/src/main/java/com/truereport/technician/TechnicianInspectionService.java:1629` (seeds `FL/FR/RL/RR`); `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:11` | GENUINE_IMPL_WORK | REC-05 - point-list configuration served from the pin; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:182`; carries T-07, C3-02 |
| TCH-01 | Score consistency: server rejects out-of-tolerance mismatch; override requires a reason | PARTIALLY_IMPLEMENTED (MED) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:12`; `docs/enterprise-implementation-audit/16-TECHNICIAN-AUDIT.md:16` | GENUINE_IMPL_WORK | REC-06 - tolerance 422 + override reason field; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:189`; carries T-03 |
| INT-01 | Org user can enter any covered branch (select-workshop) | PARTIALLY_IMPLEMENTED (MED) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:13`; `docs/enterprise-implementation-audit/04-M1-TENANCY-AUDIT.md:50-54` | GENUINE_IMPL_WORK | REC-04 - `GET /org/branches` (or covered branches in `/me`) feeding the chooser; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:73-74` |
| M5-PUSH | M5-07 push: technician client registers/unregisters the device token and deep-links to the job | PARTIALLY_IMPLEMENTED (MED) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:14` (server done, client absent) | GENUINE_IMPL_WORK | REC-07 - client push SDK + login/sign-out lifecycle; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:152-153`; carries M5-07 |
| ARCH-01 | `MasterContentService` split into 8 responsibilities | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:15` | GENUINE_IMPL_WORK | REC-18 (P2) - split or record an explicit keep decision; carries C2-01 |
| C-DELTA-1 | Legacy `nameAr/labelAr` translation fold-in retired | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:16`; `docs/enterprise-implementation-audit/13-CATEGORIES-ITEMS-AUDIT.md:14` | GENUINE_IMPL_WORK | REC-19 (P2) - remove after client rollout, keep read compatibility; carries C1-01 |
| REP-01 | `pdfReady` reflects renderability | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `server/src/main/java/com/truereport/reports/ReportService.java:109-112` (boolean derived from the active link only); `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:17` | GENUINE_IMPL_WORK | REC-08 - re-apply the unmerged renderability guard `0574ab88`; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:202` |
| BRND-01 | Server-side `Host -> slug` resolution for subdomains | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:18` | GENUINE_IMPL_WORK | REC-09 - servlet filter or a recorded client-only decision; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:208`; carries M4-04 |
| TCH-02 | Explicit server Start endpoint | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:19` | GENUINE_IMPL_WORK | REC-10 - idempotent `POST /technician/jobs/{id}/start`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:215`; carries T-08 |
| TCH-03 | Rejected-evidence reason persisted; offline vehicle-cover badge | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:20`; `docs/enterprise-implementation-audit/16-TECHNICIAN-AUDIT.md:22` | GENUINE_IMPL_WORK | REC-11 - persist the reason locally, add the badge; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:216` |
| R3-LANG | Report regeneration in another language | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:21` | GENUINE_IMPL_WORK | REC-12 - language parameter on generation/retry; acceptance `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:196`; carries R3-01 |
| M0-TZ | Workshop-admin timezone display | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:22` | GENUINE_IMPL_WORK | REC-13 - serve timezone to the branch session and display it; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:217`; carries M0-05 |
| JC-02-SRC | `source` on the technician create response | PARTIALLY_IMPLEMENTED (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:23` | GENUINE_IMPL_WORK | REC-14 - additive DTO field; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:218`; carries JC-02 |

### 3.4 Documentation and test infrastructure

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| DOC-01 | Tracker/README/CLAUDE.md reflect the implementation | Documentation discrepancy (MED) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:24` | GENUINE_IMPL_WORK | REC-15 - regenerate the tracker from the session log + git, keep it current; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:220-228` |
| TI-01 | Backend integration tests are isolated (each resets its data) | BLOCKED_BY_TEST_INFRASTRUCTURE (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:25`; `docs/enterprise-implementation-audit/22-TEST-EVIDENCE-REGISTER.md:38-40` | INFRASTRUCTURE | REC-16 - per-test fixtures/reset; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:77-90` |
| TI-02 | Flutter suites run every test file | BLOCKED_BY_TEST_INFRASTRUCTURE (LOW) | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/20-CONSOLIDATED-DEFECT-REGISTER.md:26`; `docs/enterprise-implementation-audit/22-TEST-EVIDENCE-REGISTER.md:23-26` | INFRASTRUCTURE | REC-17 - investigate the discovery omission, add a completeness check; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:77-90` |

### 3.5 Partial cards without a defect ID

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| L6-01 | Localization full matrix incl. staging journeys | PARTIALLY_IMPLEMENTED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `L6-01`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:243` | EXTERNAL | none - staging host row (LC9); no code card |
| M7-08 | Pilot gate signed | PARTIALLY_IMPLEMENTED | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M7-08`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:115` | FOUNDER_DECISION | none - founder signature after the gate rows; no code card |
| T-11 | Technician full-matrix QA incl. staging E2E | PARTIALLY_IMPLEMENTED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/16-TECHNICIAN-AUDIT.md:24` | EXTERNAL | none - staging row; local matrix already green |
| TPL0-01 | T1-T11 source-audit basis | PARTIALLY_IMPLEMENTED | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/inventory/classifications.json` key `TPL0-01`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:239` | FOUNDER_DECISION | REC-20 (P2) - reconstruct the basis or formally close it (founder) |

### 3.6 Runtime-unverified (deployment-dependent)

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| M6-01 | Reverse proxy | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-01`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - needs a deployment to prove; GO-LIVE O3 |
| M6-02 | Backups / restore | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-02`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - needs a host; GO-LIVE O1/O2 |
| M6-03 | Staging environment | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-03`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - staging host row |
| M6-04 | Image pipeline | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-04`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - needs a deployment |
| M6-07 | Dashboards / alerting | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-07`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - fault injection needs a live stack; GO-LIVE O4 |
| M6-08 | Error tracking | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-08`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:81` | EXTERNAL | none - 7-day uptime needs a deployment; GO-LIVE O5 |

### 3.7 Approved deferrals

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| M0-02 | Git history purge of old secret values | DEFERRED_BY_APPROVED_DECISION | INTENTIONALLY_DEFERRED | `docs/enterprise-implementation-audit/21-MISSING-IMPLEMENTATION-REGISTER.md:20`; founder decision 2026-12-15 (purge before public/external share) | APPROVED_DEFERRAL | none - execute before external share (GO-LIVE S1) |
| M5-08 | Payment gateway go-live | DEFERRED_BY_APPROVED_DECISION | INTENTIONALLY_DEFERRED | `docs/enterprise-implementation-audit/21-MISSING-IMPLEMENTATION-REGISTER.md:18`; manual invoicing decision #3; vendor pick Q79 | APPROVED_DEFERRAL | none - waits on the founder's vendor pick |
| M6-06 | Externalised rate-limit store (Redis) | DEFERRED_BY_APPROVED_DECISION | INTENTIONALLY_DEFERRED | `docs/enterprise-implementation-audit/21-MISSING-IMPLEMENTATION-REGISTER.md:21`; trigger = second API instance | APPROVED_DEFERRAL | none - seam shipped; trigger-gated |
| M6-10 | Legacy table drops (`audit_events`, `platform_admin` bool, legacy job tables, document-type table) | DEFERRED_BY_APPROVED_DECISION | INTENTIONALLY_DEFERRED | `docs/enterprise-implementation-audit/21-MISSING-IMPLEMENTATION-REGISTER.md:19`; 14-day evidence window after the 410 flip | APPROVED_DEFERRAL | none - ops after the evidence window; drop tooling exists |

### 3.8 External blocks

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| F1 | Production row-count re-verification before implementation | BLOCKED_BY_EXTERNAL_DEPENDENCY | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/17-FOUNDER-DECISIONS-VERIFICATION.md:10` | EXTERNAL | none - no production DB is reachable |
| M6-11 | External penetration test | BLOCKED_BY_EXTERNAL_DEPENDENCY | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M6-11` | EXTERNAL | none - engagement is external; GO-LIVE S4 |
| M7-06 | Legal pages reviewed and published | BLOCKED_BY_EXTERNAL_DEPENDENCY | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M7-06` | EXTERNAL | none - legal review; GO-LIVE L1 |
| M7-07 | Support mailbox / domain live | BLOCKED_BY_EXTERNAL_DEPENDENCY | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/inventory/classifications.json` key `M7-07` | EXTERNAL | none - founder/ops; GO-LIVE P1/P2 |
| GO-LIVE-OPS | Remaining ops/deployment gate rows: S4 pen-test, S5 wildcard TLS/DNS + proxy, S6 break-glass drill, B3 first invoice, B4 dunning proof, W1 demo brand, W3 legacy host links, LC9 staging journeys, O1-O5 backups/alerts/uptime, L1/L2 legal + backup residual, P1/P2 mailbox/help centre, R1/R2 rollback + restore rehearsal | BLOCKED_BY_EXTERNAL_DEPENDENCY (mixed with REQUIRES_FOUNDER_DECISION for founder rows tracked separately) | BLOCKED_EXTERNAL | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:92-115`; `docs/enterprise-implementation-audit/23-ENTERPRISE-COMPLETION-VERDICT.md:59-62` | EXTERNAL | none - gate rows; the founder sub-items are tracked by M0-02 (S1), F6 (B1/L3) and M7-08 (signature) |

### 3.9 Founder decisions

| ID | Requirement | Audit class | Reconciled status | Evidence | Owner type | Remediation card |
|---|---|---|---|---|---|---|
| F6 | Founder-confirmed AED pricing tiers (Q75) | REQUIRES_FOUNDER_DECISION | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/17-FOUNDER-DECISIONS-VERIFICATION.md:15`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:100,112` | FOUNDER_DECISION | none - founder sign-off; no code card |
| N14 | Template-governance record Q139-Q142 (plus Q137/Q138) | REQUIRES_FOUNDER_DECISION | STILL_OUTSTANDING | `docs/enterprise-implementation-audit/17-FOUNDER-DECISIONS-VERIFICATION.md:42`; `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:240-241` | FOUNDER_DECISION | none - founder sign-off; no code card |

**Excluded as already closed (not outstanding):** M0-10, M1-09, O1-02 are SUPERSEDED
(`docs/enterprise-implementation-audit/inventory/classifications.json`); the dormant
2FA code stays untouched by the 2026-12-10 founder decision.

## 4. Counts

### By reconciled status (40 rows)

| Status | Rows | Share |
|---|---|---|
| ALREADY_FIXED | 0 | 0% |
| STILL_OUTSTANDING | 23 | 57.5% |
| INCORRECTLY_CLASSIFIED | 0 | 0% |
| INTENTIONALLY_DEFERRED | 4 | 10% |
| BLOCKED_EXTERNAL | 13 | 32.5% |
| **Total** | **40** | **100%** |

### By owner type (40 rows)

| Owner type | Rows | Share |
|---|---|---|
| GENUINE_IMPL_WORK | 17 | 42.5% |
| FOUNDER_DECISION | 4 | 10% |
| INFRASTRUCTURE | 2 | 5% |
| APPROVED_DEFERRAL | 4 | 10% |
| EXTERNAL | 13 | 32.5% |
| **Total** | **40** | **100%** |

### GENUINE_IMPL_WORK separated from the rest

- **GENUINE_IMPL_WORK (17):** DEC-01, DEC-02, OFF-01, MPI-01, TCH-01, INT-01, M5-PUSH,
  ARCH-01, C-DELTA-1, REP-01, BRND-01, TCH-02, TCH-03, R3-LANG, M0-TZ, JC-02-SRC, DOC-01.
  Three are pilot blockers (DEC-02, OFF-01, DEC-01), one is pilot-adjacent (INT-01),
  thirteen are launch/post-launch partials.
- **Not implementation work (23):** FOUNDER_DECISION 4 (M7-08, TPL0-01, F6, N14);
  INFRASTRUCTURE 2 (TI-01, TI-02); APPROVED_DEFERRAL 4 (M0-02, M5-08, M6-06, M6-10);
  EXTERNAL 13 (L6-01, T-11, M6-01..04, M6-07, M6-08, F1, M6-11, M7-06, M7-07,
  GO-LIVE-OPS).
- Engineering can start 19 rows in-repo (17 + the 2 infrastructure rows); the other
  21 wait on a founder, an approval already given, or an external party.

## 5. Dependency-ordered remediation plan

Card ids are suggestions for the founder's approval - no initiative document is
created by this register and no production code was changed.

### P0 - pilot blockers (start now)

| REC | Finding | Scope | Acceptance test reference | Depends on |
|---|---|---|---|---|
| REC-01 | DEC-02 | Refuse TECHNICIAN on both select endpoints (403, stable code); resolve exactly one active assignment at login; blocked screen instead of fallback; management selects unchanged; offline queue untouched | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:30-33` | none - the M2-06 transfer cockpit exists |
| REC-02 | DEC-01 | Generate identifiers server-side (categories, items, option sets/values, legacy master data); accept absence; hide/read-only fields; never regenerate existing codes or break history | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:139-142` | none technically; sequence after REC-01 if one developer |
| REC-03 | OFF-01 | Written assessment (SQLCipher vs platform file protection vs signed residual risk) + rooted-device acceptance test; the founder signs the chosen mitigation | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:55-57` | founder mitigation decision; rooted-device environment |

### P0b - founder/ops gate (parallel, external; no REC card)

Staging host + wildcard TLS (S5/O3), 14-day backups + timed restore drill (O1/O2),
pen-test engagement (S4), legal/support readiness (L1/L2/P1/P2), push/SMS/WhatsApp
credentials, pricing sign-off (F6), pilot gate signature (M7-08). Every one is a
row in section 3 or a GO-LIVE gate row - none is code work.

### P1 - pilot-adjacent and launch partials, dependency-ordered

| REC | Finding | Scope | Acceptance test reference | Depends on |
|---|---|---|---|---|
| REC-04 | INT-01 | Org-scoped branch list (endpoint or `/me`) feeding the chooser | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:73-74` | none - first P1 (the audit classes it pilot) |
| REC-06 | TCH-01 | Reject out-of-tolerance scores (422) + override reason | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:189` | none |
| REC-08 | REP-01 | Re-apply the unmerged renderability guard `0574ab88` | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:202` | none - smallest item |
| REC-05 | MPI-01 | Point-list configuration (schema + editor + snapshot) | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:182` | after REC-02 (same item schema/editor surfaces) |
| REC-07 | M5-PUSH | Technician client token lifecycle + deep link | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:152-153` | APNs/FCM credentials (external) for full E2E |
| REC-12 | R3-LANG | Language parameter on report generation/retry | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:196` | none |
| REC-10 | TCH-02 | Idempotent server Start endpoint | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:215` | none |
| REC-11 | TCH-03 | Persist rejected reason; offline vehicle-cover badge | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:216` | none |
| REC-13 | M0-TZ | Serve timezone to the branch session; display it | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:217` | none |
| REC-14 | JC-02-SRC | Additive `source` field on the create response | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:218` | none |
| REC-09 | BRND-01 | Host -> slug servlet filter or recorded client-only decision | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:208` | M6-01 deployment for runtime proof |
| REC-15 | DOC-01 | Regenerate the tracker from the session log + git; update README/CLAUDE.md | tracker must match git and the session log (`docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:220-228`) | none - process |
| REC-16 | TI-01 | Per-test fixture reset (shared-DB pollution pair) | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:77-90` | none |
| REC-17 | TI-02 | Investigate the Flutter discovery omission; add a completeness check | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:77-90` | none |

### P2 - post-launch / continuous

| REC | Finding | Scope | Acceptance test reference | Depends on |
|---|---|---|---|---|
| REC-18 | ARCH-01 | Split `MasterContentService` or record an explicit keep decision | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:236` | next master-data change |
| REC-19 | C-DELTA-1 | Retire the `nameAr/labelAr` fold-in | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:237` | client rollout complete |
| REC-20 | TPL0-01 | Reconstruct the T1-T11 basis or formally close it | `docs/enterprise-implementation-audit/24-REMEDIATION-ROADMAP.md:239` | founder |

**Not scheduled (tracked deferrals):** M0-02 before external share, M5-08 on the
vendor pick, M6-06 on a second instance, M6-10 after the 14-day evidence window.

## 6. Limits of this reconciliation

- No `ALREADY_FIXED` row: no fix commit for any register finding exists after the
  audit (section 1 re-checks).
- No `INCORRECTLY_CLASSIFIED` row: every audited claim re-checked here matched the
  audit; nothing was reclassified.
- `BLOCKED_EXTERNAL` is kept wherever the limit is staging, ops, legal or a vendor -
  those rows are never counted as passed or failed.
- The audit's own limits carry over: no staging browser journeys, no native-device
  testing, no external pen test, and the full backend suite could not complete on a
  fresh container (OOM-killed; targeted clean run 9/9 passed). The shared-DB
  pollution pair (TI-01) is discounted from the backend failure count by the clean
  container proof, not by assumption.
