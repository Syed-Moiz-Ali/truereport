# QA Worker B (workshop) — defects, 2026-12-12

### D-B1 [S2] workshop - Overview - Literal "{date}" placeholder shown to users
Route: /workshop/overview  Viewport: 1440x900
Steps: Sign in as admin.a@, open Overview.
Expected: "Today, <today's date>" heading (and a capitalized "Jobs on the floor" label).
Actual: Heading reads literally "Today, {date}"; sub-label is lowercase fragment "jobs on the floor". Same on Workshop B overview.
Evidence: evidence/workshop/W-AUTH-01-admin-overview.png
Suspected area: workshop overview i18n/localization (message with {date} arg never substituted).  Blocks demo: no

### D-B2 [S2] workshop - Job record - Technician card contradicts vehicle card and leaks a raw UUID
Route: /workshop/jobs/<id>  Viewport: 1440x900
Steps: Open JOB-09842249 (Camry, PLT-99): vehicle card says Technician = Technician A, lower "Technician" card says "Unassigned". Open JOB-4E739F7 (created with assignment): "Technician" card shows raw UUID "01a23108-b9f7-785e-9d5c-3..." with "Created with assignment".
Expected: One consistent technician name everywhere; never an internal ID.
Actual: Contradictory/stale value on seeded job; raw internal UUID on newly created job.
Evidence: evidence/workshop/W-JOB-02-record-scroll.png, evidence/workshop/W-JOB-05-review-state.png
Suspected area: job record "Technician" card binding (assignment event payload instead of technician name/status).  Blocks demo: no

### D-B3 [S1] workshop - New job - VIN and odometer are secretly required although the form labels VIN "Optional"
Route: /workshop/jobs/new  Viewport: 1440x900
Steps: New job -> fill only asterisked fields (customer name/phone, make, model, plate), pick inspection + Technician A, Create job.
Expected: Job created (VIN helper text: "Optional - 17 characters if entered"); odometer has no required marker.
Actual: POST /api/v1/workshop/jobs -> 422 JOB_VALIDATION_FAILED: vehicleVin REQUIRED, odometerValue ODOMETER_INVALID. Creation only succeeds after also supplying a 17-char VIN and an odometer value (then JOB-4E739F7 created).
Evidence: evidence/workshop/W-JOB-03-after-create.png, evidence/workshop/W-JOB-03-vin-filled.png
Suspected area: create-job contract vs form requirements (server-side required fields not reflected in UI).  Blocks demo: yes

### D-B4 [S2] workshop - New job - Validation failures are silent or collapsed to a generic banner
Route: /workshop/jobs/new  Viewport: 1440x900
Steps: (1) Click Create job on the empty form. (2) Submit D-B3 payload.
Expected: Inline field errors naming the invalid fields (server returns per-field errors).
Actual: (1) Empty submit: no visible feedback at all (no navigation, no messages). (2) Server 422 field errors replaced by generic "Action failed. Try again." banner; values retained but user cannot tell which fields are wrong.
Evidence: evidence/workshop/W-JOB-03-validation.png, evidence/workshop/W-JOB-03-after-create.png
Suspected area: workshop form error mapping (validation envelope ignored).  Blocks demo: yes

### D-B5 [S3] workshop - Jobs list - Header count does not follow search/filter
Route: /workshop/jobs?status=ASSIGNED&q=Camry  Viewport: 1440x900
Steps: Jobs -> filter Assigned -> search "Camry" (1 of 2 rows shown).
Expected: Header reflects the filtered result (or is clearly the unfiltered total).
Actual: Header still reads "2 jobs · 0 need review" while only 1 row is displayed.
Evidence: evidence/workshop/W-JOB-01-search-camry.png
Suspected area: jobs list header counts (unfiltered counts reused under q/status).  Blocks demo: no

### D-B6 [S2] workshop - Templates builder - Published 30-item template renders as 0 items selected
Route: /workshop/templates/<published-v1-id>  Viewport: 1440x900
Steps: Templates -> open "Comprehensive 30-Point GCC Standard" (Published, v1, listed as 30 items).
Expected: Builder (read-only) shows the template's 30 included items/categories as selected.
Actual: "Selected 0 of 6" categories, every category 0 items, all checkboxes unchecked, "No items selected" panel — the published template looks empty. Fields themselves are correctly read-only (typing test: no change).
Evidence: evidence/workshop/W-TPL-01-version.png, evidence/workshop/W-TPL-01-readonly-test.png
Suspected area: template version detail hydration for published/platform versions in builder.  Blocks demo: no

### D-B7 [S3] workshop - Job record / Report - Endless 404 polling for report (and finding_result statuses)
Route: /workshop/jobs/<id> and /workshop/jobs/<id>/report  Viewport: 1440x900
Steps: Open any unpublished job record; watch network traffic.
Expected: Single report-status fetch (or none until a report exists); served status vocabulary.
Actual: Repeated GET /api/v1/workshop/jobs/<id>/report -> 404 in a loop (also GET /reference/statuses/finding_result -> 404). Report page itself correctly shows "Report is not ready."
Evidence: evidence/workshop/W-JOB-07-open-report.png (network log captured during run: dozens of 404s)
Suspected area: report status polling + missing finding_result reference data.  Blocks demo: no

### D-B8 [S3] workshop - Unauthorized screen - Wrong-role login lands on generic "Something went wrong"
Route: /unauthorized (workshop app)  Viewport: 1440x900
Steps: On workshop sign-in, submit technician credentials (tech.a@truereport.test).
Expected: Clear "this account cannot use the workshop app" message.
Actual: Redirect to /unauthorized showing "Something went wrong / Use your workshop account." (access is correctly denied, copy misleads).
Evidence: evidence/workshop/W-AUTH-01-tech-rejected.png
Suspected area: workshop unauthorized screen copy/heading reuse of error state.  Blocks demo: no

### D-B9 [S3] workshop - Settings - Deutsch selection persists but UI remains English
Route: /workshop/settings  Viewport: 1440x900
Steps: Settings -> select Deutsch -> reload.
Expected: German UI strings (or an honest unavailable state).
Actual: DE checkmark and "Deutsch" header pill persist after reload, but all page strings remain English.
Evidence: evidence/workshop/W-SET-01-deutsch.png
Suspected area: workshop_admin de bundle / locale application (may overlap frozen translation debt).  Blocks demo: no
