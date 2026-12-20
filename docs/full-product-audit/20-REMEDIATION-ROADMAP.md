# 20 — Remediation Roadmap

*No implementation in this audit. Ordered by severity and dependency. Effort: S ≤1 day · M ≈1 week · L >1 week (indicative, team of one to three).*

## Gate 0 — Unblock the audit itself (before any release decision)

| # | Action | Issue | Effort |
|---|---|---|---|
| 1 | Provide Docker Desktop or a MySQL 8.4 + seeded `server/.env.local`; run `mvn -B verify` | C-01, C-06 | S |
| 2 | Boot backend + 3 apps; run FLOW 01–14 with Playwright and attach evidence | C-01, C-14 | M |
| 3 | Run the three Flutter suites and the offline stress matrix | C-01, C-11, C-12 | M |

## P1 — Blockers for pilot / first customer

| # | Action | Issue | Effort |
|---|---|---|---|
| 4 | Execute a restore drill on staging and record it | C-03 | S |
| 5 | Pick the gateway vendor and go live (or explicitly defer with manual invoicing policy) | C-02 | L |
| 6 | Build the data-rights operator console | C-07 | M |
| 7 | Commission an independent penetration test after 1–2 | C-04 | L (external) |

## P2 — Significant (before launch)

| # | Action | Issue | Effort |
|---|---|---|---|
| 8 | Make the dev DB hermetic; re-baseline the two polluted integration tests | C-06 | S |
| 9 | Derive multi-point indexes from the item's location set | C-10 | S |
| 10 | Add technician change-password; settle the 2FA surface (remove or make consistent) | C-08 | S |
| 11 | Decide offline-DB encryption (implement or document accepted risk) | C-09 | M |
| 12 | Automatic sync retry with bounded backoff; storage-full handling | C-11, C-12 | M |
| 13 | Run dependency-vulnerability scans and fix highs | C-13 | S |
| 14 | Rendered report review (PDF + public page, RTL, branding) with real data | C-14 | S |
| 15 | Refresh `repo_map.md`, CLAUDE.md lists and migration notes from HEAD | C-05 | S |
| 16 | Clean the git state: merge remaining DONE branches, commit/review plan doc edits | C-15 | S |

## P3/P4 — Minor

| # | Action | Issue | Effort |
|---|---|---|---|
| 17 | Delete the empty `admin_app` directory | C-16 | S |
| 18 | Consolidate or remove rejecting reference/option-set write endpoints | C-17 | S |
| 19 | Guard CORS at prod boot; tighten the release URL guard to https | C-18 | S |
| 20 | Strip the reset token from the address bar after load | C-19 | S |
| 21 | Consolidate template builders when next touched; pick one technician UI kit | C-20 | M |
| 22 | Document MySQL (not PostgreSQL) in every ops doc; add per-module table ownership notes | C-21, C-23 | S |
| 23 | Explicit dark-mode decision | C-22 | S |

## Suggested sequence

Gate 0 → 8 → 9–12 (parallel with 1–2) → 4–7 → 13–16 → 17–23.

## Explicitly NOT recommended

Architectural rewrites, a fourth app, separate inspection engines per discipline, or reintroducing Document Types without a differentiated renderer. The evidence supports targeted fixes, not redesign.
