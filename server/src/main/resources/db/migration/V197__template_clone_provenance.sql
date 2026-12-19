-- TPL2-02: clone provenance on platform_templates (repo max V196 verified).
--
-- A cloned template records where it came from so the copy stays traceable
-- after source and copy diverge:
--   source_template_id          template the clone was made from
--   source_template_version_id  exact version whose structure was copied
--   cloned_at                   when the copy was created
--
-- Nullable and additive: every existing template and every non-clone keeps
-- NULL, and no ownership/availability predicate reads these columns.
-- No foreign key on purpose: the source may belong to another scope or
-- tenant (the copy owner can no longer see it), and templates are retired,
-- never deleted, so there is no parent row to protect.
--
-- Rollback (forward-only repo): drop the three columns; nothing depends on
-- them except the clone provenance display, which degrades to absent.

ALTER TABLE platform_templates
    ADD COLUMN source_template_id VARCHAR(36) NULL,
    ADD COLUMN source_template_version_id VARCHAR(36) NULL,
    ADD COLUMN cloned_at DATETIME(6) NULL;
