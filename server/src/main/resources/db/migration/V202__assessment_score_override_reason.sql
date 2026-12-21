-- REC-06 / TCH-01: a manual score override carries its reason.
--
-- The derived band/default score is a suggestion. When the technician
-- submits a score that differs from the resolved suggestion the reason is
-- required and stored here with the assessment; null means "no override".

ALTER TABLE platform_assessments
    ADD COLUMN score_override_reason TEXT NULL AFTER reason_code;
