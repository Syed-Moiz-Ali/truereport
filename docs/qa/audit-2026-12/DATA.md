# DATA — migrations, invariants, seeds (Q7)

Evidence: evidence/Q7/ (invariants.json, invariants2.json, tables.json, migration_replay.json).

## Migrations

- Flyway history in live DB: **92 applied** (80 SQL + 12 JDBC Java migrations), max version 158 (evidence/Q7/invariants2.json `flyway_by_type`).
- Files on disk: 52 `.sql` under server/src/main/resources/db/migration (V1..V158 with gaps). Gap explanation: 12 JDBC (Java) migrations are not .sql files; versioned SQL files vs applied count also reflects baseline/repeatable handling by Flyway config. Q0 parser: 94 CREATE TABLE names across history, 92 FOREIGN KEY mentions, 71 UNIQUE, 103 CREATE INDEX.
- **Replay on empty schema: BLOCKED** — app DB user lacks CREATE DATABASE privilege (MySQL 1044); all 52 files failed at connect to scratch DB (evidence/Q7/migration_replay.json). Not re-attempted with admin credentials (none available to tester). `mvn test` Flyway validate passes against live schema (92 migrations validated, schema v158 up to date) — that validates applied state, not a from-scratch replay.
- Live schema: 87 tables (platform_* canonical set + legacy inspection_*/master_* tables still present).

## Invariants (read-only SQL, evidence/Q7/invariants2.json)

| Check | Result |
|---|---|
| Assessments without job | 0 |
| Evidence with dangling assessment_id | 0 |
| Jobs without template_version_id | 0 |
| Job checklists without job | 0 |
| Orphan ITEM content_translations | 0 |
| Duplicate ACTIVE memberships (user+workshop) | 0 |
| platform_sync_conflicts rows | **0** (corroborates E21: no conflict has ever been recorded) |
| Null customer_name / null result_code | 0 / 0 |
| Jobs by status | CANCELLED 2, ASSIGNED 8, IN_PROGRESS 20, PUBLISHED 6, CLOSED 1, APPROVED 2 (39 total; dashboard “37 in range” is date-filtered) |
| Jobs by workshop | Workshop A 8, Workshop B 30, Syed 1, E2E-Workshop 0 (disabled) |

Counters: platform dashboard “Active jobs 31 · 37 total” vs DB grouped counts are consistent within date-range filtering (not directly comparable). Workshop/tech counts verified in UI during FULLFLOW/Q3.

## Seeds

- `POST /platform/seed/default-checklist` with `{}` -> `{created:0, skipped:66}` (Q2 malformed case): **idempotent, no duplicates on re-run**.
- Dev seed (DevDataInitializer) creates platform@/admin.a@/admin.b@/tech.a@ on boot when enabled; app booted many times during audit week with stable counts (workshops 5 incl. test-disabled; languages returned to 5 LIVE after fa/he retire).

## Deletion / retirement behaviour (from FULLFLOW E20 + Q2)

- Category with items: retire **409 CATEGORY_IN_USE** — even after its item is retired (D-FF-10 leftover E2E-CAT).
- Templates/items/document-types: retire **200 despite references** (snapshots frozen); workshop template retire leaves `currentPublishedVersionId` pointing at a RETIRED version.
- Option values: retire 200 even when used in assessments (historical snapshots keep codes).
- Config health after mass retire: still only TRANSLATIONS error — **does not flag dangling references** (known gap, still open).
