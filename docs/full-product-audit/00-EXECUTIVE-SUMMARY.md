# 00 — Executive Summary

**Audit date:** 2026-12-20 · **Commit audited:** `d844a814` (equals `main` tip; checked out on `feat/o0-01-options-audit` with 5 uncommitted enterprise-plan doc edits in the working tree) · **Auditor stance:** independent, no responsibility for implementation.

## What this audit is

A fresh, evidence-first assessment of the whole product: three Flutter apps + public report/marketing surfaces, one Spring Boot modular monolith, MySQL schema, offline sync, reports, deployment. It is **not** a verification that the enterprise plan succeeded.

## Method and honest limits

| Evidence class | Meaning | Used here |
|---|---|---|
| Runtime-verified | I executed it in this session | Git state, repo gates (`npm run gate` → **PASS, 0 findings**), backend compile (background, see §Evidence) |
| Code-verified | Read in source with file:line evidence | Most of this report |
| Blocked | Environment prevents it | **All database-backed tests, all end-to-end workflows, all Playwright UI review** — this machine has **no Docker and no MySQL**, and no backend/DB is running |
| Untested | No evidence either way | Marked as such, never counted as passing |

The brief assumes PostgreSQL; the product actually uses **MySQL 8.4** (Flyway MySQL migrations, Testcontainers MySQL in CI). That assumption mismatch is itself recorded as a documentation risk.

## Headline numbers (measured this session)

- Flutter apps: platform_admin 106 lib files / 46,939 lines (test 23,457) · workshop_admin 113 / 34,853 (test 22,698) · technician 170 / 35,187 (test 31,002) · ui_gallery 12 / 2,604 · `admin_app` **empty directory**.
- Shared packages: 10 (includes `template_editor`, absent from CLAUDE.md).
- Backend: 575 Java main files, 56 controllers, **361 endpoint mappings**, 12 `@Scheduled` workers, 23 packages (includes billing, push, webhook, dataprivacy, demo).
- Migrations: 106 (92 SQL + 14 Java), max **V200**, next free V201; **132 distinct tables** created across live SQL migrations.
- Server tests: 280 files / 64,203 lines. Enterprise tracker: 107 cards.

## What the evidence supports

The product has grown far beyond the three-app inspection MVP: billing/subscriptions, branding/white-label, webhooks, push, data privacy, self-signup, a marketing site, template stages, and a fully org-based tenancy model are present in code. The repo gates pass at HEAD, and the architecture is coherent and heavily tested by static and unit evidence.

## What the evidence does NOT support

**Nothing in this session proves that any of the 14 end-to-end business workflows actually run.** Without Docker/MySQL I could not boot the backend, run integration tests, or drive the apps with Playwright. Any claim of production readiness is therefore **UNVERIFIED**, not confirmed, regardless of what the plan tracker says.

## Principal findings (consolidated; details in 17)

1. **P0-none established by code review alone**; runtime security testing was not possible (no pen test conducted, none claimed).
2. Documentation drift is real: `docs/repo_map.md` is dated 2026-11-30 at `4f7ccfb`; CLAUDE.md omits `template_editor` and five backend packages; PROGRESS migration notes lag (V185 → actual V200).
3. `client/apps/admin_app` is a stale empty directory that contradicts the documented app list.
4. The working tree is not clean and not on `main` (label-only difference: same commit), so "main at d844a814" is true for the commit, false for the checkout state.
5. Hardcoded multi-point indexes (`FL, FR, RL, RR`) remain in the technician checklist service (`TechnicianInspectionService.java:1629`) regardless of the item's location set.
6. The technician app has no change-password surface (workshop and platform do).
7. Several earlier-audit findings in this engagement are now **resolved at HEAD** (exit guard on the item sheet, recorded skip states, evidence-blob cleanup, field-aware band chips, workshop tenant switch) and are recorded as resolved, not repeated.

## Readiness verdicts (see 19 for blockers and scoring)

| Level | Verdict |
|---|---|
| Internal demonstration | **CONDITIONALLY READY** (builds/gates pass; runtime demo blocked on this machine, not proven) |
| Controlled customer pilot | **NOT READY** (no runtime verification of core flows in this audit) |
| First paying customer | **NOT READY** |
| Public commercial launch | **NOT READY** |
| Enterprise-scale deployment | **UNVERIFIED** |

## Evidence

- Gate run: `npm run gate` → `gate: PASS (no new findings vs baseline)` (0 findings).
- Backend compile: see PROGRESS.md ledger (background run at HEAD).
- Everything else: code references inline in each document.
