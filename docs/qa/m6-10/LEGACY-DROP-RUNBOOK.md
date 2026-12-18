# M6-10 - Legacy drops: evidence, gates and runbook

Status: **TOOLING DONE; DROPS DEFERRED** (2026-12-18). No legacy table has been
dropped and none may be dropped until the evidence record in §8 is complete.

Spec: `docs/enterprise-plan/M6-scale-ops.md` §D (V181 row), §G.6, §L, §M;
`docs/enterprise-plan/M2-permissions-console.md` §G.8 / M2 rule 8.
Upstream evidence contract: `docs/qa/m2-05/LEGACY-RETIREMENT.md`.
Tooling: `tools/ops/legacy-evidence.mjs`, `docs/qa/m6-10/legacy-drop.sql`.

## 1. Why nothing is dropped in this card (honesty rule)

M2 §G.8 / M2 rule 8: legacy endpoints get 410 **only after** the evidence
window (zero-call metrics + no client caller) - **never silently**. V181 is
"evidence-gated" for the same reason.

The `legacy_endpoint_total` counter shipped only in M2-05 (2026-12-16), and
`LEGACY_JOBS_RETIREMENT` is still OFF. A 14-day zero-call window therefore
**cannot exist yet**, so this card delivers the evidence tool, the gated
manual drop script and this runbook. The actual drops are a later, separately
reviewed action recorded in PROGRESS.

## 2. Scope

### 2.1 Group A - `audit_events` (legacy audit archive)

Frozen since M2-02: `PlatformAuditService` and `FieldAuditService` write
`platform_audit_events` only, and the archive is no longer read. Dropping it
needs a freeze period of at least one release plus an unchanged row count.

### 2.2 Group B - `users.platform_admin` boolean

Superseded by `users.platform_role` (V165, M2-01). The boolean is still mapped
by `identity/User.java` and kept in sync by `HierarchyService`; the column may
be dropped only after a release where the entity no longer maps it and the
role has been authoritative for at least one release. V165 itself marks the
flag "dropped in M6".

### 2.3 Group C - legacy workshop job bridge

Minimum named set: `inspection_jobs`, `job_assignments` (the tables behind the
M2-05 bridge, `WorkshopJobController`). The FK closure of `inspection_jobs` is:

| Table | FK parent | Live reader today |
|---|---|---|
| `job_assignments` | inspection_jobs | `WorkshopJobService` (legacy bridge) |
| `inspection_item_snapshots`, `assessments`, `findings`, `inspection_final_snapshots`, `consent_records`, `inspection_status_history` | inspection_jobs | legacy inspection execution - verify before drop |
| `evidence_assets` | inspection_jobs | `RetentionService` (soft-deleted evidence purge) |
| `evidence_derivatives` | evidence_assets | verify before drop |
| `reports`, `report_versions`, `report_generation_jobs`, `report_artifacts`, `public_share_links` | inspection_jobs / reports / report_versions | `PublicReportService` legacy fallback, `LegacyReportService` (frozen), `RetentionService`, report-generation worker |
| `delivery_requests`, `delivery_attempts`, `delivery_webhook_events` | inspection_jobs / report_versions / public_share_links / delivery_requests | `RetentionService` |

### 2.4 Ambiguity log (spec §D V181 says "legacy job tables (`inspection_jobs` etc.)")

The spec does **not** enumerate "etc.". Two readings exist:

1. **Narrow:** `inspection_jobs` + `job_assignments` only (the M2-05 bridge).
2. **FK closure:** every table above - the only reading that is technically
   executable, because MySQL refuses to drop a parent while child FKs exist.

Several closure tables still have live code readers (§2.3), so choosing the
closure reading now would mean deleting live code paths in the same change -
far beyond this card. Until the spec owner/founder resolves it, the drop
script requires `@legacy_jobs_closure_approved := 1` (a signed-off review
naming exactly which closure tables are dropped) and aborts if any closure
table still has rows.

**Explicitly NOT in scope** (not named by V181; do not drop under this card):
`users` (only the one column), `workshop_memberships`, `invitations`,
`refresh_tokens`, `workshop_templates`, `template_versions`, `template_items`,
the legacy master-content tables (`master_categories`, `master_inspection_items`,
`master_item_versions`, `localized_content`, `master_reasons`, `equipment`,
`master_dropdowns`, `master_dropdown_values`, `guide_images`). Most are still
read by live code (e.g. `MasterContentService`, `LocalizedContent`); they need
their own evidence and their own card.

## 3. Evidence procedure (fills §8)

Run on the same day for **every** environment (dev, staging, production).

1. **Traffic - 14 days, zero calls on every legacy path.**
   ```powershell
   $env:PROMETHEUS_TOKEN = '<token from the ops vault>'   # optional, env only
   node tools/ops/legacy-evidence.mjs --prometheus-url http://<host>:9090 --days 14
   ```
   Attach the table output (or `--json`). PASS requires every path at 0 calls.
   Expect the three paths `/workshop/legacy/jobs`,
   `/workshop/legacy/jobs/counts`, `/workshop/legacy/jobs/{id}/assignments`.
   The counter must have been deployed for the whole window (M2-05 §4.4).

2. **Client callers - zero.**
   The same command greps `client/` for `legacy/jobs`, `workshop/legacy` and
   `workshopJobs`; only the dead getter declaration in
   `api_endpoints.dart` may remain (M2-05 §5). Delete it before the flip so a
   future caller cannot resurrect traffic.

3. **Frozen row counts** (record the exact numbers in §8):
   ```sql
   SELECT COUNT(*) FROM audit_events;
   SELECT COUNT(*) FROM inspection_jobs;
   SELECT COUNT(*) FROM job_assignments;
   SELECT COUNT(*) FROM users WHERE platform_admin = 1;
   -- every closure table in §2.3 (must be 0 to proceed)
   SELECT 'reports', COUNT(*) FROM reports
   UNION ALL SELECT 'report_versions', COUNT(*) FROM report_versions
   UNION ALL SELECT 'public_share_links', COUNT(*) FROM public_share_links
   UNION ALL SELECT 'delivery_requests', COUNT(*) FROM delivery_requests
   UNION ALL SELECT 'evidence_assets', COUNT(*) FROM evidence_assets;
   ```

4. **No open customer/support ticket** about the workshop job archive.

Any count that is non-zero is not automatically a blocker - it is a decision:
the data is migrated/exported, or the drop is refused.

## 4. The 410 release (still before any drop)

1. Set `LEGACY_JOBS_RETIREMENT=true` (env) or
   `truereport.legacy.jobs-retirement: true` for one release.
2. Verify all three routes answer `410` with `code=LEGACY_ENDPOINT_RETIRED`
   and that `legacy_endpoint_total{outcome="retired"}` stays at zero.
   Any `retired` traffic is a caller to contact - stop.
3. Rollback: set the flag back to `false` and redeploy (no code/migration).

## 5. Backup precondition (M6-02)

A fresh encrypted backup (< 36h old) with a verified restore drill must exist
before the drop, or take an ad-hoc dump and verify it by restoring to a scratch
schema. Never put credentials on the command line:

```powershell
mysqldump --single-transaction --routines --triggers --databases $env:DB_NAME > backup-m610.sql
```

DDL auto-commits - this backup is the **only** rollback path.

## 6. Drop execution

Preconditions: §8 complete and signed, 410 release observed, backup verified,
closure review signed (`@legacy_jobs_closure_approved := 1`).

1. Restore the backup into a scratch database, point the parameters at the
   §8 record and run the script there with `@dry_run := 1`. Every printed
   count must match §8.
2. On the real host, run `docs/qa/m6-10/legacy-drop.sql` with the mysql CLI in
   batch mode (`mysql --batch --default-character-set=utf8mb4 < legacy-drop.sql`)
   so any guard error aborts.
3. Set `@dry_run := 0` only after the dry run is reviewed. Each group (A, B, C)
   aborts independently; a re-run skips tables already dropped.

## 7. Verification after the drop

```sql
SHOW TABLES LIKE 'audit_events';                 -- empty
SHOW COLUMNS FROM users LIKE 'platform_admin';   -- empty
SHOW TABLES LIKE 'inspection_jobs';              -- empty
```

Then boot the API (Flyway + Hibernate validate) and run a smoke login/job
list. **Note the schema drift:** a manual drop is not recorded by Flyway, so a
fresh database still creates the tables from V1-V187. A later, guarded Flyway
migration can record the drop once every environment has it - it must carry the
same guards, not a blind `DROP TABLE IF EXISTS`.

## 8. Evidence record (fill before any drop)

| Field | Value |
|---|---|
| Record id (`@evidence_record`) | |
| Environment | dev / staging / production |
| Date / operator | |
| Traffic output attached (14d, all paths 0) | |
| Client callers (0, getter deleted?) | |
| Counter deployed whole window | yes / no |
| `audit_events` rows (`@audit_events_expected_rows`) | |
| `users.platform_admin=1` rows | |
| `inspection_jobs` rows (`@inspection_jobs_expected_rows`) | |
| `job_assignments` rows (`@job_assignments_expected_rows`) | |
| Legacy freeze timestamp (`@legacy_frozen_at`) | |
| 410 release observed (date/tag) | |
| Backup reference + restore verified | |
| Closure review (§2.4) signed | yes / no |
| Founder/owner approval | |

## 9. Rollback

- Before the drop: none needed - nothing changed.
- After the drop: restore the §5 backup into the database (the only path;
  DDL is not transactional), redeploy the matching release, smoke-test.
- The 410 flag is independent of the drops: set it to `false` to serve the
  archive again while the tables still exist.

## 10. Known limitations

- Evidence must be gathered per environment; this repo holds no running
  Prometheus, so the tool was verified with fixtures only (`--self-test`).
- The drop script was statically reviewed, not executed (no MySQL client in
  the authoring session). It must be dry-run on a restored copy first.
- The FK-closure reading of V181 (§2.4) is unresolved; the script refuses to
  drop until it is signed off and the closure tables are empty.
