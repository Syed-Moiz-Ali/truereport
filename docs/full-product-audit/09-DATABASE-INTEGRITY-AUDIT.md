# 09 — Database Integrity Audit

*Phase C · HEAD `d844a814` · schema review from migrations; database execution BLOCKED (no MySQL/Docker on this machine).*

## Facts

- Engine: **MySQL 8.4** (Flyway MySQL migrations; CI Testcontainers MySQL 8.4). The audit brief's PostgreSQL assumption is wrong.
- 106 migrations (92 SQL + 14 Java), forward-only, max `V200__evidence_customer_visibility.sql`, next free V201. Archived v1 set: 15 files under `db/archive/v1`.
- **132 distinct tables** created across live SQL migrations (measured this session from migration sources).
- Org model enforced: `organisations`, `organisation_memberships`, `organisation_membership_branches`, `org_backfill_report`, with `V164__Enforce_org_not_null` (contract: CLAUDE.md migration note, PROGRESS M1-04).
- Snapshot/history tables present: `inspection_jobs`, `inspection_item_snapshots`, `inspection_final_snapshots`, `report_versions`, `report_artifacts`, `platform_job_submissions`, `platform_job_results`.
- Constraints exist in migrations: FK examples in `V103__platform_clean_content_constraints.sql` (template versions → template, current version FK, template items → item version), `V105` (jobs → template version), `V106` (technician checklist → template version), unique keys on tokens and per-item assessments.
- PII columns are encrypted at the application layer (`PiiCipher`/`SecretCipher`), with a key ring for legacy rows (M0-02).

## Checks

| Check | Status | Evidence |
|---|---|---|
| FK/unique/nullability inventory | PARTIAL — spot-checked in migrations, not exhaustively enumerated | migration sources |
| Index coverage / EXPLAIN of hot queries | BLOCKED | needs live DB (R-4 in plan) |
| Clean install from empty DB | BLOCKED | needs MySQL; `MigrationIntegrityTest` exists and runs in CI with container |
| Upgrade from a previous deployed version | BLOCKED | needs a seeded DB |
| Orphan/duplicate rows | BLOCKED | needs data |
| Historical immutability (snapshot pinning) | CODE-VERIFIED at design level | jobs pin template version; report versions immutable; V200 evidence-visibility table |
| Backup/restore readiness | DOCUMENTED, NOT EXECUTED | `deploy/BACKUP-RESTORE.md`, `deploy/backup` |
| Shared dev DB hygiene | **KNOWN PROBLEM** | PROGRESS records integration failures caused by accumulated data (`ContentReviewBackfillCoverageTest`, `EntitlementEnforcementIntegrationTest`) |

## Findings

| ID | Severity | Finding |
|---|---|---|
| DB-01 | P2 | No local DB ⇒ the migration path at HEAD (V200) is unverified in this audit; CI is the only stated proof and was not re-run. |
| DB-02 | P2 | Shared development database is not hermetic: integration tests fail from accumulated rows/counters. Re-run on a clean container before trusting any green claim. |
| DB-03 | P3 | 132 tables in one schema for a modular monolith; module-table ownership is by convention only (no per-module schemas). Acceptable, but boundary drift (e.g., `masterdata` vs `localization` tables) relies on review discipline. |
| DB-04 | P3 | Restore drill is documented but was not executed in this session (no DB). |
| DB-05 | P3 | Encryption of PII at the application layer means a DB dump still contains encrypted blobs; key custody is the real control (deployment concern). |

## Verdict

**No schema-level P0 found by static inspection; integrity is UNVERIFIED in this environment.** The schema is extensive, versioned and forward-only with real FKs and encrypted PII. What is missing in this audit is execution evidence (empty-DB install, upgrade, restore drill, orphan checks) and a hermetic test database.
