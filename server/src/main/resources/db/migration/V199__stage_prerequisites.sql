-- TPL4-02: prerequisite stage for road-test safety (repo max V198 verified).
--
-- platform_template_stages.prerequisite_stage_code
--   The code of another stage in the SAME template version that must be
--   complete before this stage's items are executable (templates-redesign.md
--   §C.6/§G.10; the column is specified in §D and was deliberately deferred by
--   TPL4-01). Codes are stable inside a version (a rename keeps the code), so
--   the reference is by code, not id. NULL = no prerequisite: every existing
--   row and every template without stages behaves exactly as today.
--   The rule (must exist, never self, no cycles) is enforced by
--   TemplateStageValidator on save and again at publish; MySQL cannot express
--   an acyclic check, so the column is plain data here.
--
-- No backfill and no seed.
--
-- Rollback (forward-only repo): drop the column. Stage rows and item mappings
-- are untouched, and code that never sends a prerequisite behaves as before.
ALTER TABLE platform_template_stages
    ADD COLUMN prerequisite_stage_code VARCHAR(60) NULL AFTER sort_order;
