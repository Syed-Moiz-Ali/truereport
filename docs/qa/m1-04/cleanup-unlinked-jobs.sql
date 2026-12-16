-- M1-04b one-off dev-DB cleanup (founder decision 2026-12-16): the 6 platform_jobs
-- with no matching workshops row are QA fixture debris (same-minute batch creation
-- 2026-12-16 01:53-01:57, references RDY-*/FX4W-*/JOB-* fixture signatures, orphaned
-- workshop_ids since deleted). Listed explicitly; children deleted first (FK order).
-- Executed against the local dev DB only; idempotent (deletes by explicit id list).
--
-- Jobs: cd6e4315-30e7-4355-90b9-27e40fea624c, f585c633-b73a-45b7-980a-ecdbbe006f76,
--       b2babb92-51b8-4bdb-9c38-12d929803e57, 58c186b4-a7b6-492b-8170-b7535effeaef,
--       1eb994aa-eedb-4b7b-b911-37e66aca790e, 01a27c91-71e2-7119-b0e3-9b3100943237

DELETE FROM delivery_attempts WHERE delivery_request_id IN (SELECT id FROM delivery_requests WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237')
    OR report_version_id IN (SELECT id FROM platform_report_versions WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'))
    OR public_share_link_id IN (SELECT id FROM platform_public_links WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237')));

DELETE FROM delivery_webhook_events WHERE delivery_request_id IN (SELECT id FROM delivery_requests WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237')
    OR report_version_id IN (SELECT id FROM platform_report_versions WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'))
    OR public_share_link_id IN (SELECT id FROM platform_public_links WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237')));

DELETE FROM delivery_requests WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237')
    OR report_version_id IN (SELECT id FROM platform_report_versions WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'))
    OR public_share_link_id IN (SELECT id FROM platform_public_links WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'));
DELETE FROM platform_public_links WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_report_documents WHERE report_version_id IN (SELECT id FROM platform_report_versions WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'));

DELETE FROM platform_report_versions WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_assessment_issue_values WHERE assessment_id IN (SELECT id FROM platform_assessments WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'));

DELETE FROM platform_assessment_measurements WHERE assessment_id IN (SELECT id FROM platform_assessments WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237'));

DELETE FROM platform_assessments WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_job_assignments WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_job_checklists WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_job_status_history WHERE job_id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
DELETE FROM platform_jobs WHERE id IN (
    'cd6e4315-30e7-4355-90b9-27e40fea624c','f585c633-b73a-45b7-980a-ecdbbe006f76',
    'b2babb92-51b8-4bdb-9c38-12d929803e57','58c186b4-a7b6-492b-8170-b7535effeaef',
    '1eb994aa-eedb-4b7b-b911-37e66aca790e','01a27c91-71e2-7119-b0e3-9b3100943237');
