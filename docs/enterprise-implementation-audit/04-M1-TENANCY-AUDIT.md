# 04 - M1 Organisation & Tenancy Audit

Audited at HEAD `5f914e2`. Plan source: `M1-organisation-tenancy.md`,
`technician-job-creation.md` (JC), `00-decisions.md` (tenant model, JWT v2,
management-controlled assignment).

Backend evidence: `mvn -B verify` 2026-12-21 (see `22-TEST-EVIDENCE-REGISTER.md`
and `inventory/surefire-summary.tsv`). Client evidence: Flutter suites
(technician 748, workshop 504, platform 556, auth package 78) all green.

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M1-01 | Platform guard + pure guards | `platform_guard_test.dart` 4/4 in the green platform suite; workshop guard tests green; technician guard unchanged | VERIFIED_COMPLETE |
| M1-02 | Domain/session v2 (6 roles, org fields, ORG template scope) | `domain_v2_test` inside the auth package suite (78 green); `OrgPermission`/role code read | VERIFIED_COMPLETE |
| M1-03 | JWT v2 claims + CurrentUser v2 + select endpoints | `JwtV2ScopeIntegrationTest` 8 run / 0 fail at HEAD; `CurrentUserService.java:84-200` claim-shape and stored-selection checks read | VERIFIED_COMPLETE |
| M1-04 | Org schema + backfill + enforce | `V161-V164` applied to the live schema (Flyway current version 200); `OrgBackfillMigrationTest` 3 run / 3 skipped locally (needs Docker or `MIGRATION_TEST_PASSWORD`); founder approved the backfill report (`00-decisions.md`) | VERIFIED_COMPLETE (migration applied; backfill test skipped in this env) |
| M1-05 | Atomic org+branch+owner creation | `OrganisationCreateIntegrationTest` 7 run / 0 fail at HEAD; `OrganisationService.create` single transaction including the M3 trial hook (`OrganisationService.java:199`) | VERIFIED_COMPLETE |
| M1-06 | Tenant-keyed providers + switch protocol | `tenant_switch_test.dart` ×9 inside the green workshop suite; `TenantKey`/provider keying read | VERIFIED_COMPLETE (one integration gap, INT-01) |
| M1-07 | Platform shell hoist + nav model | Platform suite green incl. router-shell and predicate tests; `ShellRoute` read | VERIFIED_COMPLETE |
| M1-08 | Upload-limit alignment | `EvidenceUploadLimitInterceptorTest` 5/5, `EvidenceUploadLimitHttpTest` 3/3, `UploadLimitConfigTest` 3/3 at HEAD | VERIFIED_COMPLETE |
| M1-09 | Locale init + fallback | Superseded by L1/L2 | SUPERSEDED |
| M1-10 | Persist reference taxonomy | Workshop/platform reference persistence tests green in both app suites | VERIFIED_COMPLETE |
| M1-11 | Drift schema v2 offline scoping | `schemaVersion => 2`; scope columns + indexes on every offline table (`offline_database.dart:33-67`); `bindScope` (`offline_store.dart:248-266`); technician offline suites green | VERIFIED_COMPLETE |
| M1-12 | Snapshot pin guarantees | `SnapshotPinGuaranteesIntegrationTest` 8/8 plus the pin fixture suite (TechnicianTemplatePin 5, OptionSnapshotRegression 5, JobConcurrency 11, EvidenceRuleMinimums 1, UnifiedTemplateWorkflow 1) all green at HEAD; eager pin call `JobCreationService.java:268`; serving/saves/sync read `pin.require(job)` (`TechnicianInspectionService.java:313,510,594`) and reject hash mismatch | VERIFIED_COMPLETE |
| JC-01 | Shared creation core + source column | `V171 platform_jobs.source`; `JobCreationService` used by both paths | VERIFIED_COMPLETE |
| JC-02 | Technician create endpoint (+20/h, consent) | `TechnicianJobCreateRateLimitHttpTest` green in the backend suite; forced assignee (`JobCreationService.java:193`), consent (`:166-167`), branch from context only | VERIFIED_COMPLETE (response `source` field deferred per card note - minor) |
| JC-03 | Self-service template list + opt-in | `V172`; endpoint and gate read; backend suite green | VERIFIED_COMPLETE |
| JC-04 | Branch toggle + per-tech override | `V173`; `assertTechnicianCreateAllowed` in the shared core; workshop settings tests green | VERIFIED_COMPLETE |
| JC-05 | Offline jobs replay | `offline_jobs` table; technician offline replay tests green (748-test suite) | VERIFIED_COMPLETE |
| JC-06 | Technician New Job screens | New-job widget/golden tests in the green technician suite; no org/branch/assignee selection in the form | VERIFIED_COMPLETE |
| JC-07 | Admin visibility (badge + notify) | Workshop suite green (source badge, creator, inbox); `source`/`createdByName` in the job DTO | VERIFIED_COMPLETE |
| JC-08 | Meter/suspension enforcement for creates | Delivered through M3-02/M3-04: `EntitlementService.checkJobCreate` ONLINE 402 / REPLAY flagged / suspended 403 (`EntitlementService.java:126-147,291`), `SuspensionSweepTest`+`IntegrationTest` green, `SuspensionPublicLinkTest` green. The PROGRESS row still says TODO | VERIFIED_COMPLETE (tracker row stale) |

## Gaps and defects

- **DEC-02 (HIGH)** - management-controlled technician assignment is not
  server-enforced. **Runtime-confirmed** on the live backend (dev seed):
  technician login lands on WORKSHOP scope, then
  `POST /auth/select-organisation` returns **HTTP 200 with scope=ORG**, and
  `POST /auth/select-workshop` returns 200 (`evidence/dec02-runtime-probe.log`).
  Workshop-admin and platform selects still work, and the previous access token
  401s after a select. Statically: `AuthController.java:130-146` guards the select
  endpoints with `isAuthenticated()` only; `accessibleBranches` returns every
  active branch membership for any role (`CurrentUserService.java:228-273`);
  login falls back to a remaining membership instead of a blocked screen
  (`AuthService.resolveLoginSelection:563-612`). The technician app itself has no
  switcher.
- **INT-01 (MEDIUM)** - an org user with no branch membership gets an empty
  branch chooser: there is no org-scoped branch list endpoint (recorded in
  M1-06 notes; `GET /platform/organisations/{id}/branches` is platform-only).
  Server-side `select-workshop` would allow org-covered branches, but the client
  only lists served memberships.
- **M1-06 note** - the technician branch switch gap above is the same root issue
  as DEC-02.

## Summary

| Classification | Cards |
|---|---|
| VERIFIED_COMPLETE | M1-01..M1-08, M1-10..M1-12, JC-01..JC-07 (with the JC-02 minor note) |
| VERIFIED_COMPLETE via M3 | JC-08 |
| SUPERSEDED | M1-09 |
| Defects opened | DEC-02, INT-01 |
