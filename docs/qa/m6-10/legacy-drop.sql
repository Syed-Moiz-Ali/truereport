-- ===========================================================================
-- M6-10 - Legacy table drops (MANUAL, EVIDENCE-GATED, NEVER A FLYWAY MIGRATION)
-- ===========================================================================
-- Spec: docs/enterprise-plan/M6-scale-ops.md §D V181 row + §G.6 + §L
--       docs/enterprise-plan/M2-permissions-console.md §G.8 / M2 rule 8
-- Procedure + evidence record: docs/qa/m6-10/LEGACY-DROP-RUNBOOK.md
-- Evidence tool: tools/ops/legacy-evidence.mjs
--
-- HARD RULES
--   * This file is NOT in db/migration and must never be added to Flyway.
--     It is executed by hand, on purpose, only after the runbook evidence
--     record is complete and signed off.
--   * Default mode is DRY RUN (@dry_run = 1): every guard runs, every count is
--     printed, nothing is dropped. Flip to 0 only in a reviewed run.
--   * DDL auto-commits in MySQL: there is NO rollback inside this script.
--     The only rollback is restoring the M6-02 backup (runbook §6).
--   * Run against a restored copy of production first, then the real host.
--   * Invoke with the mysql CLI in batch mode so an error aborts the script:
--       mysql --batch --default-character-set=utf8mb4 <legacy-drop.sql
--     (a GUI client that does not honour DELIMITER or keeps running after an
--     error MUST NOT be used).
--   * The guards abort (SIGNAL SQLSTATE '45000') on any unexpected state.
--     Each section is skipped when its main table is already gone, so a
--     re-run after a partial run is safe. An aborted run leaves the m610_*
--     helper procedures behind; the next run drops and recreates them (or run
--     the cleanup block at the end of the file by hand).
--
-- GROUPS (spec §D V181 names three):
--   A. audit_events              - frozen legacy audit archive
--   B. users.platform_admin      - boolean superseded by users.platform_role
--   C. inspection_jobs + FK closure - legacy workshop job bridge
--   The "inspection_jobs etc." closure is AMBIGUOUS in the spec (runbook §2.4);
--   section C drops only tables with zero rows after an explicit review.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 0. Parameters - every NULL/0 value below BLOCKS its section.
-- ---------------------------------------------------------------------------
SET @dry_run := 1;                       -- 0 only in a reviewed, backed-up run
SET @evidence_record := NULL;            -- runbook §8 record id, e.g. 'M610-2026-12-18-prod'
SET @legacy_frozen_at := NULL;            -- DATETIME the legacy tables were frozen
SET @audit_events_expected_rows := NULL;  -- exact count from the evidence record
SET @platform_admin_entity_removed := 0;  -- 1 = a release WITHOUT the entity field is live
SET @legacy_jobs_flag_release := 0;       -- 1 = LEGACY_JOBS_RETIREMENT=true ran >= 1 release
SET @legacy_jobs_closure_approved := 0;   -- 1 = runbook §2.4 closure review signed off
SET @inspection_jobs_expected_rows := NULL;
SET @job_assignments_expected_rows := NULL;

-- ---------------------------------------------------------------------------
-- 1. Helpers + one procedure per group (IF-blocks are only legal in routines)
-- ---------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS m610_guard;
DROP PROCEDURE IF EXISTS m610_exec;
DROP PROCEDURE IF EXISTS m610_run;
DROP PROCEDURE IF EXISTS m610_drop_table;
DROP PROCEDURE IF EXISTS m610_assert_empty;
DROP PROCEDURE IF EXISTS m610_section_a;
DROP PROCEDURE IF EXISTS m610_section_b;
DROP PROCEDURE IF EXISTS m610_section_c;

DELIMITER $$

-- Abort the script unless p_ok is exactly 1.
CREATE PROCEDURE m610_guard(p_ok INT, p_what VARCHAR(255))
BEGIN
  IF p_ok IS NULL OR p_ok <> 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = p_what;
  END IF;
END$$

-- Execute a statement unconditionally (guards/checks).
CREATE PROCEDURE m610_exec(p_sql TEXT)
BEGIN
  SET @m610_stmt_sql := p_sql;
  PREPARE m610_stmt FROM @m610_stmt_sql;
  EXECUTE m610_stmt;
  DEALLOCATE PREPARE m610_stmt;
END$$

-- Print (dry run) or execute (real run) one DDL statement.
CREATE PROCEDURE m610_run(p_dry_run INT, p_ddl TEXT)
BEGIN
  IF p_dry_run = 1 THEN
    SELECT CONCAT('DRY RUN: would execute: ', p_ddl) AS m610_action;
  ELSE
    SET @m610_stmt_sql := p_ddl;
    PREPARE m610_stmt FROM @m610_stmt_sql;
    EXECUTE m610_stmt;
    DEALLOCATE PREPARE m610_stmt;
    SELECT CONCAT('EXECUTED: ', p_ddl) AS m610_action;
  END IF;
END$$

-- Drop one table if it still exists (idempotent re-run), honouring dry run.
CREATE PROCEDURE m610_drop_table(p_dry_run INT, p_table VARCHAR(64))
BEGIN
  DECLARE v_exists INT DEFAULT 0;
  SELECT COUNT(*) INTO v_exists
    FROM information_schema.tables
   WHERE table_schema = DATABASE() AND table_name = p_table;
  IF v_exists = 0 THEN
    SELECT CONCAT('SKIP (already dropped): ', p_table) AS m610_action;
  ELSE
    CALL m610_run(p_dry_run, CONCAT('DROP TABLE `', p_table, '`'));
  END IF;
END$$

-- Abort if any table in a comma-separated list exists with rows.
-- Missing tables are fine (already dropped); reports the first blocking table.
CREATE PROCEDURE m610_assert_empty(p_tables TEXT)
BEGIN
  DECLARE v_rest TEXT DEFAULT p_tables;
  DECLARE v_name TEXT;
  DECLARE v_exists INT DEFAULT 0;
  WHILE v_rest IS NOT NULL AND v_rest <> '' DO
    SET v_name := SUBSTRING_INDEX(v_rest, ',', 1);
    SET v_rest := IF(LOCATE(',', v_rest) > 0,
                     SUBSTRING(v_rest, LOCATE(',', v_rest) + 1), '');
    SELECT COUNT(*) INTO v_exists
      FROM information_schema.tables
     WHERE table_schema = DATABASE() AND table_name = v_name;
    IF v_exists = 1 THEN
      SET @m610_q := CONCAT('SELECT COUNT(*) INTO @m610_n FROM `', v_name, '`');
      CALL m610_exec(@m610_q);
      IF @m610_n > 0 THEN
        SELECT v_name AS m610_blocking_table, @m610_n AS m610_rows;
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'M6-10: a legacy closure table still has rows - see the runbook closure review';
      END IF;
    END IF;
  END WHILE;
END$$

-- ---------------------------------------------------------------------------
-- A. audit_events
--    Evidence: M2-02 audit unification shipped, legacy table frozen (no
--    writers, no readers), freeze period >= one release, count unchanged.
-- ---------------------------------------------------------------------------
CREATE PROCEDURE m610_section_a()
BEGIN
  DECLARE v_exists INT DEFAULT 0;
  SELECT 'M6-10/A audit_events' AS m610_section;
  SELECT COUNT(*) INTO v_exists
    FROM information_schema.tables
   WHERE table_schema = DATABASE() AND table_name = 'audit_events';
  IF v_exists = 0 THEN
    SELECT 'audit_events already dropped - section A skipped' AS m610_action;
  ELSE
    CALL m610_guard(@evidence_record IS NOT NULL AND @evidence_record <> '',
      'M6-10/A: set @evidence_record (runbook §8)');
    CALL m610_guard(@legacy_frozen_at IS NOT NULL,
      'M6-10/A: set @legacy_frozen_at to the recorded freeze timestamp');
    CALL m610_guard(@audit_events_expected_rows IS NOT NULL,
      'M6-10/A: set @audit_events_expected_rows from the evidence record');

    SELECT COUNT(*) INTO @m610_audit_rows FROM audit_events;
    SELECT CONCAT('audit_events rows: ', @m610_audit_rows,
                  ' (expected ', @audit_events_expected_rows, ')') AS m610_count;

    CALL m610_guard(@m610_audit_rows = @audit_events_expected_rows,
      'M6-10/A: audit_events row count changed since the evidence record - re-run evidence');

    SELECT COUNT(*) INTO @m610_audit_new
      FROM audit_events WHERE occurred_at > @legacy_frozen_at;
    CALL m610_guard(@m610_audit_new = 0,
      'M6-10/A: audit_events received rows after the freeze timestamp - a writer still exists');

    CALL m610_drop_table(@dry_run, 'audit_events');
  END IF;
END$$

-- ---------------------------------------------------------------------------
-- B. users.platform_admin boolean
--    Evidence: platform_role has been authoritative for >= 1 release, no
--    code maps the boolean any more (User entity field removed), and the
--    boolean agrees with platform_role for every row.
-- ---------------------------------------------------------------------------
CREATE PROCEDURE m610_section_b()
BEGIN
  SELECT 'M6-10/B users.platform_admin' AS m610_section;
  CALL m610_guard(@evidence_record IS NOT NULL AND @evidence_record <> '',
    'M6-10/B: set @evidence_record (runbook §8)');
  CALL m610_guard(@platform_admin_entity_removed = 1,
    'M6-10/B: deploy a release whose User entity no longer maps platform_admin first');

  SELECT COUNT(*) INTO @m610_pa_col
    FROM information_schema.columns
   WHERE table_schema = DATABASE() AND table_name = 'users'
     AND column_name = 'platform_admin';
  SELECT CONCAT('users.platform_admin column present: ', @m610_pa_col) AS m610_count;

  SET @m610_pa_mismatch := -1;
  CALL m610_exec(IF(@m610_pa_col = 1,
    'SELECT COUNT(*) INTO @m610_pa_mismatch FROM users WHERE (platform_admin = 1 AND (platform_role IS NULL OR platform_role NOT IN (''OWNER'',''BILLING'',''SUPPORT_RO''))) OR (platform_admin = 0 AND platform_role IS NOT NULL)',
    'SET @m610_pa_mismatch := 0'));
  SELECT CONCAT('platform_admin/platform_role disagreements: ', @m610_pa_mismatch) AS m610_count;
  CALL m610_guard(@m610_pa_mismatch = 0,
    'M6-10/B: platform_admin and platform_role disagree - role sync not verified');

  CALL m610_run(@dry_run, IF(@m610_pa_col = 1,
    'ALTER TABLE users DROP COLUMN platform_admin',
    'SELECT ''platform_admin already dropped'' AS m610_action'));
END$$

-- ---------------------------------------------------------------------------
-- C. inspection_jobs + job_assignments (+ FK closure)
--
--    AMBIGUITY (documented, runbook §2.4): the spec says "legacy job tables
--    (inspection_jobs etc.)". The FK closure below is the full set of tables
--    that reference inspection_jobs directly or transitively; several are
--    still read by live code today (reports/public_share_links by the public
--    report fallback, delivery_requests and evidence_assets by retention).
--    Therefore this section drops NOTHING unless every closure table is
--    empty AND @legacy_jobs_closure_approved = 1 records the review.
--
--    Evidence: M2-05 >= 14-day zero-call window, flag ON for a release,
--    row counts frozen/zero, no client callers.
-- ---------------------------------------------------------------------------
CREATE PROCEDURE m610_section_c()
BEGIN
  DECLARE v_exists INT DEFAULT 0;
  SELECT 'M6-10/C inspection_jobs closure' AS m610_section;
  SELECT COUNT(*) INTO v_exists
    FROM information_schema.tables
   WHERE table_schema = DATABASE() AND table_name = 'inspection_jobs';
  IF v_exists = 0 THEN
    SELECT 'inspection_jobs already dropped - section C skipped' AS m610_action;
  ELSE
    CALL m610_guard(@evidence_record IS NOT NULL AND @evidence_record <> '',
      'M6-10/C: set @evidence_record (runbook §8)');
    CALL m610_guard(@legacy_jobs_flag_release = 1,
      'M6-10/C: LEGACY_JOBS_RETIREMENT=true must have run for at least one release');
    CALL m610_guard(@legacy_jobs_closure_approved = 1,
      'M6-10/C: the FK-closure review (runbook §2.4) is not signed off');
    CALL m610_guard(@inspection_jobs_expected_rows IS NOT NULL
                 AND @job_assignments_expected_rows IS NOT NULL,
      'M6-10/C: set the frozen row counts from the evidence record');

    SELECT COUNT(*) INTO @m610_ij FROM inspection_jobs;
    SELECT COUNT(*) INTO @m610_ja FROM job_assignments;
    SELECT CONCAT('inspection_jobs rows: ', @m610_ij, ' (expected ', @inspection_jobs_expected_rows, ')') AS m610_count;
    SELECT CONCAT('job_assignments rows: ', @m610_ja, ' (expected ', @job_assignments_expected_rows, ')') AS m610_count;

    CALL m610_guard(@m610_ij = @inspection_jobs_expected_rows,
      'M6-10/C: inspection_jobs row count changed since the evidence record');
    CALL m610_guard(@m610_ja = @job_assignments_expected_rows,
      'M6-10/C: job_assignments row count changed since the evidence record');

    SELECT COUNT(*) INTO @m610_ij_new
      FROM inspection_jobs WHERE created_at > @legacy_frozen_at OR updated_at > @legacy_frozen_at;
    CALL m610_guard(@m610_ij_new = 0,
      'M6-10/C: inspection_jobs changed after the freeze timestamp');

    -- FK closure, children first. Every table must be empty: data that still
    -- exists is migrated or explicitly exported first - never dropped blindly.
    CALL m610_assert_empty(
      'delivery_webhook_events,delivery_attempts,delivery_requests,public_share_links,report_artifacts,report_generation_jobs,report_versions,reports,evidence_derivatives,evidence_assets,inspection_status_history,consent_records,inspection_final_snapshots,findings,assessments,inspection_item_snapshots,job_assignments');

    -- Drops in dependency order (children first; each statement independent
    -- and auto-committing; existing tables only).
    CALL m610_drop_table(@dry_run, 'delivery_webhook_events');
    CALL m610_drop_table(@dry_run, 'delivery_attempts');
    CALL m610_drop_table(@dry_run, 'delivery_requests');
    CALL m610_drop_table(@dry_run, 'public_share_links');
    CALL m610_drop_table(@dry_run, 'report_artifacts');
    CALL m610_drop_table(@dry_run, 'report_generation_jobs');
    CALL m610_drop_table(@dry_run, 'report_versions');
    CALL m610_drop_table(@dry_run, 'reports');
    CALL m610_drop_table(@dry_run, 'evidence_derivatives');
    CALL m610_drop_table(@dry_run, 'evidence_assets');
    CALL m610_drop_table(@dry_run, 'inspection_status_history');
    CALL m610_drop_table(@dry_run, 'consent_records');
    CALL m610_drop_table(@dry_run, 'inspection_final_snapshots');
    CALL m610_drop_table(@dry_run, 'findings');
    CALL m610_drop_table(@dry_run, 'assessments');
    CALL m610_drop_table(@dry_run, 'inspection_item_snapshots');
    CALL m610_drop_table(@dry_run, 'job_assignments');
    CALL m610_drop_table(@dry_run, 'inspection_jobs');
  END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------------
-- 2. Run the three groups in order (A, B, C). Each aborts on its own guards.
-- ---------------------------------------------------------------------------
CALL m610_section_a();
CALL m610_section_b();
CALL m610_section_c();

-- ---------------------------------------------------------------------------
-- 3. Cleanup - helper procedures never stay behind.
-- ---------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS m610_guard;
DROP PROCEDURE IF EXISTS m610_exec;
DROP PROCEDURE IF EXISTS m610_run;
DROP PROCEDURE IF EXISTS m610_drop_table;
DROP PROCEDURE IF EXISTS m610_assert_empty;
DROP PROCEDURE IF EXISTS m610_section_a;
DROP PROCEDURE IF EXISTS m610_section_b;
DROP PROCEDURE IF EXISTS m610_section_c;

SELECT CONCAT('M6-10 finished (dry_run=', @dry_run,
              ', evidence=', COALESCE(@evidence_record, '<unset>'), ')') AS m610_done;
