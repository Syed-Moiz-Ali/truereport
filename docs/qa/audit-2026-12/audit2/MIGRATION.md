# MIGRATION — clean install replay, seed idempotency (Wave E)

## Local replay: BLOCKED (exact commands and errors)

Preconditions attempt (2026-12-13):

```
mysql.exe --host=127.0.0.1 --user=root -e "SELECT 1"        -> ERROR 1045 (28000) Access denied for user 'root'@'localhost' (using password: NO)
mysql.exe --host=127.0.0.1 --user=root --password=<redacted> -e "SELECT 1"
                                                            -> ERROR 1045 (28000) Access denied ... (using password: YES)
CREATE SCHEMA truereport_audit2_tmp  (as truereport app user, via pymysql)
                                                            -> ERROR 1044 (42000) Access denied for user 'truereport'@'localhost' to database 'truereport_audit2_tmp'
docker --version                                            -> not recognized (Docker not installed)
```

The app DB user (`truereport`, from run-backend.ps1) has rights on the `truereport` schema only; no root credential is available to the tester and Docker is absent. Per brief: **BLOCKED with exact reason — not skipped.**

## Mitigating clean-install evidence (CI)

`.github/workflows/ci.yml` java job (lines 67–155) performs a true clean install on every push:

1. Fresh MySQL 8.4 service container, empty `truereport` database.
2. `mvn -B -DskipTests package` → boot app **twice** (`boot_once || exit 1` ×2): first boot runs all Flyway migrations (92: 80 SQL + 12 JDBC) on the empty schema and seeds dev data; second boot proves seeder/restart idempotency (find-or-create users, seed checklist).
3. `mvn -B test` against the seeded schema.

Local corroboration: Flyway `validate` passes (92 migrations, schema v158 up to date — mvn test logs in AUDIT.1 background run); live DB has 87 tables; seed endpoint re-run returns `{created:0, skipped:66}` (AUDIT.1 Q2).

## Timings / counts recorded

- Migration files on disk: 52 `.sql` (V1–V158 sparse) + 12 JDBC migrations = 92 applied (flyway_schema_history by type: SQL 80 rows incl. repeatables/baselines, JDBC 12).
- Replay duration: not measurable locally (blocked); CI boot-to-seeded completes within the 90-iteration ×2s poll per boot (both boots succeed every run — see ci.yml boot_once).
- Schema/table counts: live 87 tables (evidence/Q7/tables.json); Q0 parser found 94 CREATE TABLE names across history (legacy tables dropped by later clean-baseline migrations).

## Recommendation

Give CI (or a dedicated QA database grant) a throwaway-schema privilege and add a `flyway:migrate` clean-install job that asserts `flyway_schema_history` = 92 applied on an empty DB, so replay stops depending on the side-effect of boot-twice. See IMP-41 in ../IMPROVEMENTS.md.
