Status: DRAFT, last updated 2026-12-10

# VERIFICATION GUIDE — proving work is truly complete

## a. Standard checks (every card)

| Check | Command (from repo root unless stated) |
|---|---|
| Repo gates | `npm run gate` (root `package.json` scripts) |
| Backend build+tests | `mvn -B verify` in `server/` (post M0-09; before that `-DskipTests` does NOT count as verification — say so) |
| Migration on empty DB | Fresh Testcontainers MySQL through Flyway XIII latest (part of `mvn verify`; explicit for migration cards) |
| Flutter analyze | `flutter analyze --fatal-infos` in `client/` |
| Flutter tests (touched apps) | `flutter test` in each touched app dir |
| Golden diffs | Per-screen diff review recorded; **never bulk-accept** (R-6) |
| Secret scan | gitleaks (CI) + manual grep for literal patterns in touched files |
| Working tree | `git status --short` shows only intended files |
| Type safety | Server: compile warnings = errors as configured; Client: analyze fatal-infos (above) |

## b. Per-module mandatory extra checks (from each module's §L/§N)

| Module | Mandatory extras |
|---|---|
| M0 | Boot fails on placeholder secrets; prometheus auth test; forgot-password E2E + session revoke; auth burst 429; timezone round-trip; release-build guard crash; hermetic CI green from clean checkout |
| M1 | Tenancy isolation suite (cross-branch 404s, area-manager branch predicates); select-flow + refresh-preserves-selection; migration backfill report reviewed; offline replay order + rejected-retained; upload-limit alignment (decision #10 values) |
| M2 | Authz matrix tests (OWNER/BILLING/SUPPORT_RO §J); last-owner guard; hybrid parity (admin+public same snapshot); audit single-table count; vocabulary diff test; legacy-counter zero |
| M3 | Suspension matrix (decision #9: links readable, creates/publish/invite blocked); meter boundary (limit+1), distinct-seat counting; VAT fixtures; concurrent invoice numbering gapless; dunning emails (fake SMTP) |
| M4 | Contrast unit boundaries; PDF goldens branded vs default (diff = brand only); subdomain + legacy-host link resolution (R-3); logo sniff/size rejections; unbranded = zero-diff goldens |
| M5 | API-key lifecycle + scope/branch binding + hash-only storage scan; webhook signature/dedupe/backoff/dead-letter; fixture-receiver delivery; provider sandbox sends; gateway stub signature/idempotency |
| M6 | Restore drill timed (≤RTO 4h); lease concurrency test (2 workers); proxy body-limit + TLS wildcard test; export/delete isolation (2-org fixture); alert fault-injection on staging |
| M7 | Signup E2E (verify→provision→wizard→first job); abuse limits; pricing page reflects DB prices; demo refresh idempotent + meter-exempt |
| JC-01..08 | Tech-create E2E online+offline; idempotent replay (one job); cross-branch template 404; consent-required rejection; 21st create/hour → 429; suspended replay retained |

## c. Evidence rules

- Every "done" claim cites: exact command + output snippet, test name, or file:line.
- "Should work" / "looks right" = not verified. Paste failures honestly; a red
  verification report with a blocked card beats a green claim without evidence.
- Screenshots/goldens: name the screen + both states compared (before/after or branded/default).
- Numbers (counts, limits, prices): cite the config/migration/constant they came from.

## d. Rollback check (every card with migrations or behavioural change)

1. State the revert path in the plan block (git revert / config flip / column-ignore).
2. For migrations: prove expand-phase reversibility (drop-new-objects) before enforce;
   after enforce, rollback = restore pre-migration backup — name the backup taken.
3. For auth/token changes: prove old tokens/clients still work or state the forced re-login window.
4. Record rollback proof in the verification report (command or test), not just intent.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
