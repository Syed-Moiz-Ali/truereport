-- R2-02: per-evidence customer sharing flag.
-- Q135: DOCUMENT evidence stays hidden from the customer public report until a
-- workshop admin explicitly shares it. PHOTO/VIDEO continue to publish through
-- their PUBLIC_FULL derivatives (normalized_key), so this flag governs DOCUMENT
-- listing/links only and changes no existing behaviour.
-- Forward-only. Rollback: old code never reads the column, so it can be left in
-- place; a compensating migration would DROP COLUMN customer_visible.
ALTER TABLE platform_evidence_assets
    ADD COLUMN customer_visible BOOLEAN NOT NULL DEFAULT FALSE;
