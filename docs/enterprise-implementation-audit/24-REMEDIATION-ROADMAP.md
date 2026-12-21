# 24 - Final Remediation Register

Every confirmed outstanding requirement at HEAD `5f914e2`, with the exact gap,
affected components, evidence, severity, required fix, dependencies, acceptance
tests, pilot/launch classification and effort. Grouped into dependency-ordered
phases. No production fix is implemented by this audit - each entry needs the
founder's approval to start.

Severity: HIGH / MED / LOW. Effort: S (<1 day) / M (1-3 days) / L (1-2 weeks).

---

## Phase 0 - Pilot blockers

### DEC-02 - Management-controlled technician assignment is not enforced server-side (HIGH, pilot)

- **Requirement:** FOUNDER-DEC-02 (2026-12-16); `00-decisions.md`, M1/M2/T docs.
- **Gap:** technician sessions can call `POST /auth/select-organisation` and
  `/auth/select-workshop`; login resolves ORG scope (or falls back to another
  membership) when a technician has more than one accessible branch.
- **Affected:** backend `identity/AuthService`, `identity/api/AuthController`,
  `shared/security/CurrentUserService`; technician app error handling (blocked screen).
- **Evidence:** `AuthController.java:130-146` (`isAuthenticated()` only);
  `AuthService.java:315-366` (`rawOrgAccess`/`rawBranchAccess`), `:563-612` (selection);
  `CurrentUserService.java:228-327`; `T11-READINESS.md:121-127` (own record).
- **Required fix:** (1) refuse TECHNICIAN on both select endpoints with a stable 403 code; (2) resolve exactly one active branch assignment at login for technicians (server-side), issuing a WORKSHOP-scoped token; (3) when no active assignment exists, return a blocked state (no fallback to another membership) that the technician app renders as a blocked screen; (4) keep management selects unchanged; (5) keep the transfer cockpit as the only branch-change path.
- **Dependencies:** none. The transfer cockpit (M2-06) already exists.
- **Acceptance tests:** technician select-org -> 403; technician select-branch -> 403; single-assignment technician login -> WORKSHOP token on that branch; revoked assignment + another membership -> blocked, not switched; workshop admin/owner selects still 200; transfer revokes the old session; offline queue untouched; historical jobs stay in their branch.
- **Pilot/launch:** pilot blocker. **Effort:** M (2-3 d).

### OFF-01 - Offline device data protection gate has no artifact (HIGH, pilot)

- **Requirement:** approved reconciliation audit §6 (mandatory pilot gate):
  written assessment (SQLCipher vs platform file protection vs founder-signed
  residual risk) + rooted-device acceptance test before pilot devices hold
  customer evidence.
- **Gap:** the technician Drift DB (`truereport_offline`) is opened without any
  cipher or key (`offline_database.dart:73-81`); raw evidence BLOBs and job payloads
  (customer identifiers) sit in plaintext. Session tokens are in secure storage,
  but no key protects the offline data. No assessment or test exists.
- **Affected:** technician app offline layer (`offline_database.dart`,
  `offline_store.dart`), evidence storage, key management.
- **Evidence:** `offline_database.dart:73-81`; repo-wide search: no SQLCipher / DB key
  anywhere; `reconciliation-audit.md:65-77,125`.
- **Required fix:** decide and implement one of (a) SQLCipher with a key in platform
  secure storage, (b) platform file-based encryption, (c) founder-signed residual-risk
  acceptance; then a rooted-device acceptance test proving the DB is unreadable
  without the key (or the signed risk), preserving the existing queue on migration.
- **Decision steps:** (1) founder chooses a/b/c; (2) if a/b: key lifecycle (secure
  storage, rotation, migration of the existing plaintext DB), open the DB with the
  key on every platform incl. web (web residual documented); (3) rooted-device image
  test; (4) if c: founder signs a written acceptance naming the data classes at risk
  (evidence photos, plates, documents, customer identifiers) and the mitigation.
- **Dependencies:** founder decision; device test environment.
- **Acceptance tests:** rooted-device image: DB file unreadable without key;
  queue survives migration; sign-out/account-change behaviour unchanged;
  branch switch rebinds without wipe; app starts offline after migration.
- **Pilot/launch:** pilot blocker. **Effort:** M-L (decision + test; SQLCipher migration
  is the larger option).

### INT-01 - No org-scoped branch list for the chooser (MED, pilot)

- **Requirement:** M1 §F select-workshop for covered branches; ORG users must reach their branches.
- **Gap:** the client only lists served memberships; `GET /platform/organisations/{id}/branches`
  is platform-only, so an ORG_OWNER/ADMIN with no branch membership sees an empty chooser
  even though the server would allow the select.
- **Affected:** backend `identity/AuthService` + `/me` DTO; workshop app branch chooser.
- **Evidence:** M1-06 notes in `PROGRESS.md`; `AuthService.meResponse:300-307`;
  `SecurityConfig.java:147`.
- **Required fix:** return covered branches for the active org (or add `GET /org/branches`)
  and feed the chooser; keep neutral 404 for foreign ids.
- **Dependencies:** none.
- **Acceptance tests:** ORG_ADMIN without branch membership lists all covered branches and
  can select-workshop; AREA_MANAGER lists only assigned; foreign branch 404.
- **Pilot/launch:** pilot. **Effort:** S-M.

### TI-01 / TI-02 - Test isolation and silent test discovery drops (LOW-MED, process)

- **Requirement:** hermetic, trustworthy suites (M0-09).
- **Gap (TI-01):** `EntitlementEnforcementIntegrationTest` mutates the dev-seeded plan and
  subscription without reset, and `ContentReviewBackfillCoverageTest` depends on a clean paged
  queue; both fail on the long-lived shared DB. Proven state pollution: the first passes 5/5 on
  a clean Testcontainers MySQL, and the failure reproduces even for one method.
- **Gap (TI-02):** bulk `flutter test` discovery silently omits a subset of test files
  (reproduced twice: 47/86 technician files; the omitted files pass when run explicitly).
  This audit re-ran every omitted file individually; the cause is still unknown.
- **Affected:** backend integration tests; Flutter test harness.
- **Required fix:** reset fixtures per test / unique data; investigate the Flutter runner
  omission (report it upstream if it is a tool bug) and keep a "no file silently skipped" check.
- **Pilot/launch:** process. **Effort:** S for TI-01, M for TI-02.

### External deployment and founder rows (GO-LIVE gate)

| Gate | Outstanding | Owner | Classification |
|---|---|---|---|
| S1 | Git history purge | Founder/ops | DEFERRED (before external share) |
| S4 | External pen-test + fixes | Founder/external | BLOCKED_EXTERNAL |
| S5 | Wildcard TLS/DNS, proxy deployed | Founder/ops | BLOCKED_EXTERNAL |
| S6 | Break-glass owner recovery drill | Founder+dev | PENDING |
| B1 | Founder-confirmed AED tiers (Q75) | Founder | REQUIRES_FOUNDER_DECISION |
| B3 | First real invoice with accountant format | Founder/accountant | BLOCKED_EXTERNAL |
| B4 | Dunning proof on staging | Dev | BLOCKED_EXTERNAL (staging) |
| W1 | Branded demo org across surfaces | Dev | PARTIAL (demo brand pending) |
| W3 | Legacy host links after subdomain launch | Dev/ops | BLOCKED_EXTERNAL |
| LC9 | Playwright journeys on staging | Dev | BLOCKED_EXTERNAL |
| O1 | 14-day backup history | Founder/ops | BLOCKED_EXTERNAL |
| O2 | Timed restore drill by named owner | Founder/ops | BLOCKED_EXTERNAL |
| O3 | Staging deployment of prod artifacts | Dev/ops | BLOCKED_EXTERNAL |
| O4 | Alerts fault-injected on a live stack | Dev | BLOCKED_EXTERNAL |
| O5 | Error tracking + 7-day uptime | Dev/ops | BLOCKED_EXTERNAL |
| L1/L2 | Legal pages + backup residual | Founder/legal | BLOCKED_EXTERNAL |
| L3 | Pricing founder checks/competitor | Founder | REQUIRES_FOUNDER_DECISION |
| P1/P2 | Mailbox monitored; help centre live | Founder/dev | BLOCKED_EXTERNAL |
| R1/R2 | Rollback and restore rehearsed | Dev/ops | BLOCKED_EXTERNAL |
| - | Pilot gate signature | Founder | PENDING |

---

## Phase 1 - Public-launch hardening

### DEC-01 - Backend-generated identifiers (HIGH, launch)

- **Requirement:** FOUNDER-DEC-01 (2026-12-16 global rule); AGENT-PLAYBOOK hard rule.
- **Gap:** forms and APIs still require admin-typed codes for categories, items,
  option sets/values and legacy master data (full inventory in
  `17-FOUNDER-DECISIONS-VERIFICATION.md`).
- **Affected:** backend `MasterContentService`, `PlatformOptionSetService`,
  `PlatformItemService`, request DTOs (`ItemCreateRequest.stableCode`,
  `CatalogItemRequest.code`, `CategoryRequest.code/slug`, `OptionSetRequest.code`,
  `OptionValueRequest.code`); platform app `item_create_page.dart`,
  `categories_screen.dart`, `option_sets_editors.dart`, `option_sets_value_editor.dart`;
  DB columns holding the codes.
- **Required fix:** (1) server generates codes at create when absent (slug from name + uniqueness suffix, or opaque id), for categories, items, option sets, values and the legacy clean tables; (2) request DTOs keep optional code fields (old clients) and ignore/validate them; (3) client forms hide the field and display the generated code read-only where useful; (4) no regeneration on rename/translation; (5) clone/duplicate mints new ids; (6) keep system enum/unit codes and business inputs untouched; (7) historical snapshot references stay valid.
- **Dependencies:** none technically; touches several modules, so sequence after pilot-blocking fixes.
- **Acceptance tests:** every create form has no technical code input; API create without code succeeds and is unique/stable; old clients sending a code still succeed; rename/translation never changes the code; duplicate/clone mints new ids; concurrent creates produce unique codes (no 500); snapshot/historical references unchanged; regression per entity (category, item, option set, value, legacy reason/equipment/dropdown).
- **Pilot/launch:** launch hardening (rule compliance). **Effort:** M-L.

### M5-PUSH - Technician push client missing (MED, launch)

- **Requirement:** M5-07 (push notifications) and M5 §I.
- **Gap:** server provider + device-token API done; the technician app never registers
  or unregisters a token and has no deep link.
- **Affected:** technician app (FCM/APNs plugin, login/sign-out lifecycle), backend
  `/technician/devices` (exists).
- **Acceptance tests:** login registers one token per (user, platform); sign-out
  unregisters; push deep-links to the job; fake transport test on both sides.
- **Pilot/launch:** launch. **Effort:** M.

### M5-08 - Payment gateway go-live (MED, launch decision)

- **Requirement:** M5-08 / M3-08 seam.
- **Gap:** not implemented; manual provider only.
- **Dependencies:** founder vendor pick (Q79) and AED support confirmation.
- **Pilot/launch:** launch-tier unless the founder signs a decision to stay manual.
  **Effort:** M after the vendor is chosen.

### M6-10 - Legacy table drops (MED, launch/ops)

- **Requirement:** M6-10 / M2-05 evidence window.
- **Gap:** no table dropped; tooling and gated drop script shipped.
- **Dependencies:** 14 consecutive days of zero legacy calls after the 410 flip.
- **Pilot/launch:** launch housekeeping. **Effort:** M.

### M0-02 - History purge (MED, before external share)

- **Requirement:** 00-decisions 2026-12-15 exception.
- **Gap:** old secret values remain in git history (revoked but present).
- **Pilot/launch:** required before the repo is public/shared. **Effort:** S (ops).

### MPI-01 - Configurable measurement points (MED, launch)

- **Requirement:** C 2026-12-11 update (points are configuration), C3-02/T-07.
- **Gap:** server seeds FL/FR/RL/RR for every multi-point item; only saved measurement indexes are added; schema has only `multi_point BOOLEAN`.
- **Affected:** `TechnicianInspectionService.multiPointIndexes:1624-1638`, item schema/editor, snapshot.
- **Acceptance tests:** custom point list served in the pin; no default four when configured otherwise; technician renders served list; historical snapshots unchanged.
- **Pilot/launch:** launch. **Effort:** M.

### TCH-01 - Score consistency remainder (MED, launch)

- **Requirement:** T-03 design §4.
- **Gap:** server recomputes silently instead of rejecting a mismatch beyond tolerance; manual override has no reason field.
- **Acceptance tests:** out-of-tolerance client score -> 422; override with reason accepted; no reason -> rejected for safety-critical.
- **Pilot/launch:** launch. **Effort:** S-M.

### R3-LANG - Report language regeneration (LOW, launch)

- **Requirement:** R3-01.
- **Gap:** selector exists; no endpoint accepts a language for generation/retry.
- **Acceptance tests:** regenerate the same job in ar/es/fr; stored PDF content matches the language; historical versions unchanged.
- **Pilot/launch:** launch. **Effort:** S-M.

### REP-01 - `pdfReady` renderability guard (LOW, launch)

- **Gap:** `pdfReady` is derived from an active link only (`ReportService.java:109-112`); the unmerged fix `0574ab88` proved the issue.
- **Fix:** require a renderable snapshot before advertising the PDF; test empty-snapshot + active link.
- **Pilot/launch:** launch. **Effort:** S.

### BRND-01 - Server-side subdomain filter (LOW, launch)

- **Gap:** client-only host resolution.
- **Fix:** add the `Host -> slug` servlet filter as specified, or record a founder decision that client-only is the target.
- **Pilot/launch:** launch (with M6-01 deployment). **Effort:** S.

### TCH-02 / TCH-03 / M0-TZ / JC-02-SRC (LOW, launch/post-launch)

| ID | Gap | Fix | Effort |
|---|---|---|---|
| TCH-02 | No server Start endpoint; IN_PROGRESS set on first save | Idempotent `POST /technician/jobs/{id}/start` | S |
| TCH-03 | Rejected evidence reason not persisted; no offline vehicle-cover badge | Persist reason locally; add badge state | S |
| M0-TZ | Workshop-admin timezone display deferred | Serve timezone to branch sessions and show it in settings | S |
| JC-02-SRC | Technician create response lacks additive `source` | Add the field to the DTO | S |

### DOC-01 - Tracker/documentation reconciliation (MED, process)

- **Gap:** PROGRESS card table stale (TPL PROPOSED while merged; JC-08 TODO though delivered;
  M4-04/M7-05 blank), Current focus contradicts rows, README "next" lines stale, M2-03A/B
  split not reflected, `CLAUDE.md` migration max says V159 while the repo is at V200,
  repo_map stale.
- **Fix:** regenerate the tracker state from the session log + git; update CLAUDE.md/README;
  keep the "latest revision" note maintained.
- **Pilot/launch:** process. **Effort:** S.

---

## Phase 2 - Post-launch / continuous

| ID | Item | Trigger | Effort |
|---|---|---|---|
| ARCH-01 | `MasterContentService` responsibility split or a recorded keep decision | Next master-data change | L |
| C-DELTA-1 | Retire `nameAr/labelAr` fold-in | Client rollout complete | S |
| M6-06 | Externalise rate limits to Redis | Second API instance | M |
| TPL0-01 | Reconstruct T1-T11 basis or formally close it | Founder | S |
| Q139-Q142 | Founder signs template governance/stage/area-manager defaults | Founder | - |
| Q137/Q138 | Founder signs transfer defaults | Founder | - |
| Q121/Q122 | Starter packs / paid differentiators | Founder | - |
| L6-01 / T-11 staging rows | Playwright and staging E2E | Staging host exists | S |
| M6-12 | Storage/sizing review | Quarterly | S |

---

## Dependency-ordered phases

1. **Phase 0a (now, no dependencies):** DEC-02, OFF-01 decision, INT-01, TI-01.
2. **Phase 0b (needs founder/external):** pricing sign-off, staging host + TLS,
   backups + drill, pen-test, legal, support mailbox, pilot gate.
3. **Phase 1 (after Phase 0):** DEC-01, MPI-01, TCH-01, M5-PUSH, R3-LANG, REP-01,
   BRND-01, DOC-01, small LOW items, gateway decision, legacy drops, history purge.
4. **Phase 2 (post-launch):** ARCH-01, C-DELTA-1, external rate limits, TPL basis,
   founder defaults, staging E2E, quarterly ops.

## What stays green and must not regress

Snapshot pinning (M1-12), tenant-keyed providers (M1-06), single audit writer
(M2-02), platform sub-role matchers and org permissions (M2-01/02), suspension
matrix (M3-04), bundled ARB localization with RTL (L), tenant branding isolation
(M4), hashed API keys / signed webhooks / SSO (M5).
