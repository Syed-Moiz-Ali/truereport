# 05 - M2 Permissions & Administration Audit

Audited at HEAD `5f914e2`. Plan source: `M2-permissions-console.md`,
`hierarchy-and-roles.md`, `cross-cutting-maps.md` §2, `00-decisions.md`.
Backend results: `inventory/surefire-summary.tsv` (mvn verify 2026-12-21).
Client results: platform 556, workshop 504, technician 748 green.

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M2-01 | Platform sub-roles + matcher split | `PlatformSubRolesIntegrationTest` 5/5 green; `PlatformRoleMigrationTest` 2 run / 2 skipped (no Docker); `SecurityConfig.java:139-147` matcher order verified (billing first, GET all roles, writes OWNER); `PlatformPermission` mapping matches §J | VERIFIED_COMPLETE |
| M2-02 | Org permissions + audit unification + vocabulary | `OrgPermissionTest` 6/6, `AuditUnificationTest` 2/2, `TaxonomyVocabularyTest` 7/7 green; `AuditOrgColumnsMigrationTest` 2 skipped; legacy `AuditService`/`AuditEvent`/`AuditEventRepository` classes are gone; only one `INSERT INTO platform_audit_events` exists (`FieldAuditService.java:96`) | VERIFIED_COMPLETE |
| M2-03 | Hybrid service splits | `HybridParityTest` 2/2 green; `PlatformTaxonomyMigrationTest` 1 skipped; clean-first dispatch read in `ReportService`/`PublicReportService`; `LegacyReportService` extracted | VERIFIED_COMPLETE (see ARCH-01 for the C-initiative continuation) |
| M2-04 | Platform console completion + AdminApi split | Platform suite 556 green (role gating tests: OWNER sees everything, BILLING suspend only, SUPPORT_RO read-only); workshop binary no longer references platform methods (workshop suite green) | VERIFIED_COMPLETE |
| M2-05 | Legacy retirement evidence + gated 410 | `LegacyJobsCoverageTest` 4/4, `LegacyJobsRetirementTest` 2/2 green; `LegacyJobsRetirement.java:33-47` flag default **false** - the 410 flip is deliberately pending the 14-day zero-call window (M2 §G.8) | VERIFIED_COMPLETE (retirement itself deferred by design) |
| M2-06 | Management transfer cockpit | `ManagementTransferIntegrationTest` 5/5, `HierarchyCoverageTest` 5/5 green; `HierarchyService.transferUser:502-544` read: reason required, source/target authz, last-admin guard, session revoke, audit with outstanding-job count, jobs stay in the branch | VERIFIED_COMPLETE |

## Role × permission matrix

See `19-ROLE-PERMISSION-MATRIX.md` (verified from `PlatformPermission`,
`OrgPermission`, `SecurityConfig` and service guards).

## Gaps and defects

- **DEC-02 (HIGH)** - a TECHNICIAN session may still call the select-org/branch
  endpoints; see `04-M1-TENANCY-AUDIT.md` and the defect register.
- **ARCH-01 (LOW/MEDIUM)** - `MasterContentService` is still one 960-line
  class (49 transactions), not the 8-service split in
  `categories-items-redesign.md` §19. C2-01 delivered config authority instead;
  no recorded decision to drop the split. Maintainability gap, no functional break.
- **Plan contradiction (documentation)** - C §23 says a suspended tenant's
  content is "frozen read-only", while M3 §G.6 (authoritative billing decision)
  blocks only creates/publish/user-invite and C5-01 pins master-data authoring as
  available in every subscription state. The code follows M3. Recorded so the
  C document is not read as a requirement.
- Governance record: Q139-Q142 remain founder-open although the TPL cards that
  depend on them were implemented with the documented defaults
  (`17-FOUNDER-DECISIONS-VERIFICATION.md` N14).

## Summary

M2-01..M2-06 all pass their named backend tests at HEAD (migration-only tests
skipped without Docker). One cross-cutting defect (DEC-02) and one
architecture gap (ARCH-01) are carried to the registers.
