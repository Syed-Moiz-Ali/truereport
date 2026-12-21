-- REC-05 / MPI-01: measurement-point labels are configuration, not code.
--
-- The ordered label list is a version payload (the Q120 survivor style: the
-- item version row is what the job snapshot pin freezes), so it lives next to
-- multi_point on platform_item_versions as a JSON array of strings.
--
-- NULL means "no explicit configuration": the served default is FL/FR/RL/RR
-- for a multi-point item (runtime fallback for old pins and unset drafts).
-- Existing multi-point versions are backfilled with that default explicitly.

ALTER TABLE platform_item_versions
    ADD COLUMN multi_point_labels_json TEXT NULL;

UPDATE platform_item_versions
SET multi_point_labels_json = '["FL","FR","RL","RR"]'
WHERE multi_point = TRUE AND multi_point_labels_json IS NULL;
