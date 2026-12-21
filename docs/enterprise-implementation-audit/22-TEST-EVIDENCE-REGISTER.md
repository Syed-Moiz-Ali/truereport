# 22 - Test Evidence Register

Revision audited: HEAD `5f914e2` (branch `feat/o0-01-options-audit`), `main` `d844a814`.
Date: 2026-12-21. Environment: Windows, MySQL 8.0.46 on 127.0.0.1:3306,
Flutter/Dart, Maven, Node, Docker Desktop (started during this pass).

All counts below come from runs in this audit; no developer report was counted.
Logs are in `evidence/`.

## Client

| Suite | Bulk discovery run | Every file run individually | Unique total |
|---|---|---|---|
| technician_app | 748 passed | 86/86 files, 748 passed | 748 |
| workshop_admin_app | 504 passed | 65/65 files, 504 passed | 504 |
| platform_admin_app | 556 passed | 60/60 files, 556 passed | 556 |
| packages/auth | 78 passed | - | 78 |
| packages/l10n | 47 passed | - | 47 |
| packages/template_editor | 27 passed | - | 27 |

**Total Flutter: 1,960 unique tests, 0 failures** (748+504+556+78+47+27). The
individual re-runs reproduce the same totals (211 files, 0 failures), so they
confirm rather than add. No golden was regenerated in this pass.

Discovery finding (TI-02, LOW observation): bulk `flutter test` output omits per-file
lines for part of the files (reproduced twice), and PowerShell `Tee-Object` writes
UTF-16LE logs that naive parsers miss. Running **every** file individually sums to
exactly the same totals (748 / 504 / 556), so no test was skipped - the evidence map
now covers 145 of the 146 cards (the exception is M0-02, whose history purge is
deferred).

## Backend (`mvn -B verify`, secrets from `server/.env.local`)

| Run | Environment | Result |
|---|---|---|
| Full suite | Shared local MySQL | **1332 run / 1 failure / 1 error / 36 skipped**. The 2 failures were the documented pair. |
| Pair isolated | Shared local MySQL | 9 run / 1 failure / 1 error - reproduces |
| One method | Shared local MySQL | Reproduces alone |
| Full suite | Fresh Testcontainers MySQL 8.4 | **INVALID** - the container was OOM-killed mid-run (exit 137). Before that point, migration tests executed on fresh schemas (e.g. `DemoOrgMigrationTest` 1/1) and `EntitlementEnforcementIntegrationTest` passed 5/5. |
| Targeted pair | Fresh Testcontainers MySQL 8.4 | **9 run / 0 failures / 0 errors - BUILD SUCCESS** (`EntitlementEnforcementIntegrationTest` 5/5, `ContentReviewBackfillCoverageTest` 4/4) |

Conclusion: both shared-DB failures are **state pollution** (`BLOCKED_BY_TEST_INFRASTRUCTURE`),
not product defects - proven by the clean-container run. Their product behaviour is
covered by `EntitlementServiceTest` 19/19 and the translation-gate unit suites, green.

Skipped-test investigation: the 36 skips in the shared-DB run are migration-only
integration tests plus `BackupRestoreDrillTest`, `PublicReportPreviewDumpTest` and one
`JobSecurityIntegrationTest` case. They skip when Docker or `MIGRATION_TEST_PASSWORD`
is absent (local fallback) - with Docker present in the clean-container run,
migration tests executed with zero skips (e.g. `DemoOrgMigrationTest`). The count is
environmental, not newly disabled tests.

JaCoCo gate: `mvn -B jacoco:report jacoco:check@check` -> **"All coverage checks have
been met", BUILD SUCCESS** (83% line / 66% branch floors) on the accumulated exec data
of this session's runs.

## Tooling / repo gates re-run this pass

`npm run gate` PASS (0 findings) · `flutter analyze --fatal-infos` clean ·
`gate_proxy_config`, `gate_observability`, `gate_staging_config`, `gate_image_pipeline`,
`gate_storage_review`, `gate_marketing_site` all PASS · marketing `node --test` 11/11 ·
legacy-evidence self-test 14/14.

## Requirement-to-evidence mapping

`inventory/requirement-evidence-map.json` maps each card to the tests/documents that
reference it by ID (backend classes cross-checked with the surefire summary; Flutter
files cross-checked with the expanded/explicit logs), merged with a curated alias
table for cards whose tests are named by feature instead of card ID.

## Not executed / not verifiable in this environment

| Requirement | Why | Classification |
|---|---|---|
| Playwright journeys on staging (LC9, T-11 staging row) | no staging host/DNS/TLS | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| Native iOS/Android device behaviour | no device/emulator in this environment | BLOCKED_BY_TEST_INFRASTRUCTURE |
| Backup restore drill on a host | no production-like host; no 14-day backup history | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| Two-instance lease/load test | single instance by decision | DEFERRED_BY_APPROVED_DECISION |
| Production deployment, wildcard TLS, alerts on a live stack, 7-day uptime | no production/staging host | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| External penetration test | founder/external engagement | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| Real SMS/WhatsApp/push vendor delivery | external credentials | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| Full backend suite on a fresh container | container OOM-killed; targeted clean run passed | BLOCKED_BY_TEST_INFRASTRUCTURE |

## Evidence quality rules applied

- A passing test is accepted only for the requirement it asserts; card evidence cites
  the named test (`02-ENTERPRISE-CARD-TRACEABILITY-MATRIX.md`, `inventory/requirement-evidence-map.json`).
- Migration-only tests that skipped are never counted as passing evidence.
- A green bulk run is never used to claim coverage of a file the runner did not execute.
