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
