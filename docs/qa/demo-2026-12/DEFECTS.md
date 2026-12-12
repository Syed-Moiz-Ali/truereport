# DEFECTS — demo readiness 2026-12 (consolidated)

Renumbering: D-A1→D-1; D-A2→D-2; D-A3→D-3; D-A4→D-4; D-A5→D-5; D-A6→D-6; D-A7→D-7; D-A8→D-8; D-A9→D-9; D-A10→D-10; D-A11→D-11; D-A12→D-12; D-A13→D-13; D-A14→D-14; D-A15→D-15; D-A16→D-16; D-B1→D-17; D-B2→D-18; D-B3→D-19; D-B4→D-20; D-B5→D-21; D-B6→D-22; D-B7→D-23; D-B8→D-24; D-B9→D-25; D-C1→D-26; D-C2→D-27; D-C3→D-28; D-C4→D-29; D-C5→D-30; D-C6→D-31; NEW-D-32→D-32; NEW-D-33→D-33; NEW-D-34→D-34

Severity: S1 = demo-blocker/wrong data, S2 = broken flow with a workaround, S3 = cosmetic/copy.

### D-1 [S3] platform - Workshop record - No jobs or activity shown for a workshop with seeded jobs
Route: /workshops/01a23108-b945-7ed8-a7c1-af8c38a8011d (Workshop A)  Viewport: 1440x900
Steps: 1) Workshops list 2) Open Workshop A 3) Check Overview/Staff/Activity tabs
Expected: Job count/list or activity for Workshop A (it has seeded jobs). Actual: Overview shows only staff counts + facility identity; Activity tab says "No workshop activity yet."
Evidence: evidence/platform/platform_workshopA_1440.png, evidence/platform/platform_workshopA_1440_activitytab.png
Suspected area: workshop detail feature  Blocks demo: no

### D-2 [S2] platform - Dashboard - Active jobs includes Closed; Flow totals contradict breakdown
Route: /dashboard  Viewport: 1440x900
Steps: 1) Open Dashboard (14D) 2) Compare KPI strip vs Jobs-by-status vs Flow card
Expected: Active jobs = Assigned + In Progress; Flow Created/Published totals consistent with deltas. Actual: Active jobs 27 = 17 InProgress + 9 Assigned + 1 Closed; Flow shows Created "0 +32" and Published "0 +2" while chart shows bars and 32 jobs in range. Published reports sublabel "3 of 5 active" also unexplained.
Evidence: evidence/platform/platform_dashboard_1440_login.png
Suspected area: dashboard stats computation  Blocks demo: no (present Jobs-by-status card, avoid narrating Flow totals)

### D-3 [S1] platform - Item Measurements (Tyre Tread) - Add band crashes the app (Flutter red screen)
Route: /checklist/items/01a2310d-dd04-7710-8473-883fede23dc0/edit (Measurements tab)  Viewport: 1440x900
Steps: 1) Checklist items 2) Open "Tyre Tread Depth (FL, FR, RL, RR)" 3) Create draft 4) Measurements 5) Add band
Expected: Add-band dialog (as on Engine Oil). Actual: Full-screen Flutter assertion crash: DropdownButton value MEASUREMENT must match exactly one item. Reproduced after stack restore (rerun shot).
Evidence: evidence/platform/platform_tyre_1440_bandadd.png, evidence/platform/platform_tyre_1440_bandadd_rerun.png
Suspected area: measurement band dialog field-code dropdown  Blocks demo: yes if touched — screen to avoid: Tyre item Measurements → Add band

### D-4 [S3] platform - Items/Templates lists - Three identical "In review" filter chips
Route: /checklist/items, /checklist/templates  Viewport: 1440x900
Steps: 1) Open Items 2) Look at status filter row
Expected: One chip per distinct status. Actual: "In review" chip rendered three times in a row (both screens).
Evidence: evidence/platform/platform_checklist_1440.png
Suspected area: status filter chip generation  Blocks demo: no

### D-5 [S3] platform - Items list - Seeded item name typo "FRINT SUSPENSION SPRING"
Route: /checklist/items  Viewport: 1440x900
Steps: 1) Open Items 2) Read first row
Expected: "FRONT SUSPENSION SPRING". Actual: "FRINT SUSPENSION SPRING" with code FRINT_SUSPENSION_SPRING (v2, Published).
Evidence: evidence/platform/platform_checklist_1440.png
Suspected area: seed data  Blocks demo: no (fix seed or avoid lingering on first row)

### D-6 [S3] platform - Template builder - Literal "{categories} / {items}" placeholders in pane header
Route: /checklist/templates/01a2310d-dd9a-7b7f-93f9-c9017919b0b8  Viewport: 1440x900
Steps: 1) Open Comprehensive 30-Point GCC Standard 2) Look at right pane header above items
Expected: e.g. "6 categories · 30 items". Actual: Literal text "{categories} categories · {items} items".
Evidence: evidence/platform/platform_template_1440_builder.png
Suspected area: template builder header localisation  Blocks demo: no (do not linger on builder header live)

### D-7 [S2] platform - Templates index - Version/item counts contradict themselves
Route: /checklist/templates  Viewport: 1440x900 and 390x844
Steps: 1) Open Global templates 2) Compare header vs card (repeat at phone width)
Expected: Consistent counts. Actual: Desktop header "1 published · 0 versions", card "v1 · 1 version · 0 items" for the 30-Point template; phone header says "1 version". Search placeholder also reads "Search items".
Evidence: evidence/platform/platform_templates_1440.png, evidence/platform/platform_templates_390.png
Suspected area: templates index aggregation  Blocks demo: no

### D-8 [S3] platform - Publish gates - Raw UUIDs and enum codes in translation-blocked dialogs
Route: /checklist/items/{id}/edit (Review & publish), /checklist/templates/{id}, /checklist/categories  Viewport: 1440x900
Steps: 1) Attempt publish of an untranslated item/template/category 2) Read blocked dialog
Expected: Human-readable entity names + statuses. Actual: Lines like "ITEM · 01a269f5-def8-… · label · es / MISSING", "TEMPLATE · 01a2310d-… · name · fr / PENDING_REVIEW".
Evidence: evidence/platform/platform_item_1440_publishattempt.png, evidence/platform/platform_template_1440_publishattempt.png
Suspected area: translation gate error presentation  Blocks demo: no (gate itself works correctly)

### D-9 [S2] platform - Categories - Rename blocked by translation gate; draft categories cannot be deleted
Route: /checklist/categories  Viewport: 1440x900
Steps: 1) Add category CAT-QA "W-QA Category" (saves as Draft) 2) Edit name → "W-QA Category Renamed" 3) Save
Expected: Rename persists. Actual: Save pops "Translation review required" dialog; rename not persisted. Draft row actions are eye/pencil/publish-check only — no delete/retire, and publish is gate-blocked, so the QA draft category is stuck in data.
Evidence: evidence/platform/platform_categories_1440_renamed.png, evidence/platform/platform_categories_1440_checkaction.png
Suspected area: category edit/publish flow  Blocks demo: no (avoid renaming categories live; CAT-QA Draft leftover may need DB cleanup)

### D-10 [S3] platform - Languages - Add-language dialog overflows (2221px hazard stripe)
Route: /profile/languages  Viewport: 1440x900
Steps: 1) Languages 2) Add language 3) View dialog unfiltered
Expected: Scrollable catalog inside dialog. Actual: Flutter "BOTTOM OVERFLOWED BY 2221 PIXELS" hazard stripe across dialog; Cancel/Add buttons overlap list rows. Searching (e.g. "Urdu") masks it.
Evidence: evidence/platform/platform_languages_1440_add.png
Suspected area: add-language dialog layout  Blocks demo: no (search-before-show workaround)

### D-11 [S3] platform - Report document types - Editing a Draft flips it to Retired
Route: /reports/document-types  Viewport: 1440x900
Steps: 1) Add "W-QA Document Report" (Draft) 2) Pencil edit label 3) Save
Expected: Label updated, Draft status kept, code kept. Actual: Label updated and code kept (W_QA_DOCUMENT_REPORT), but status pill changed Draft → Retired. New type also initially shares "#5" numbering with Tyre Alignment.
Evidence: evidence/platform/platform_doctypes_1440_edited.png, evidence/platform/platform_doctypes_1440_created.png
Suspected area: document-type edit save  Blocks demo: no

### D-12 [S3] platform - Report document types - Raw AppFailure banner on blocked activate
Route: /reports/document-types  Viewport: 1440x900
Steps: 1) Click green-check (publish/activate) on a Draft/Retired type 2) Read banner
Expected: Human message (as elsewhere: "Translation review required…"). Actual: Red banner "AppFailure(code: TRANSLATION_REVIEW_REQUIRED, messageKey: error.translation.reviewRequired)".
Evidence: evidence/platform/platform_doctypes_1440_activate.png
Suspected area: error mapping for document-type publish  Blocks demo: no

### D-13 [S3] platform - Translation desk - Header approved count stale after Approve
Route: /configuration/translations?lang=ar&scope=content  Viewport: 1440x900
Steps: 1) Approve a pending string 2) Compare header vs chips/snackbar
Expected: Header "305 of 416 approved" increments. Actual: Chips move (Pending 5→4, Reviewed 300→301, snackbar "Translation approved") but header stays "305 of 416 approved · 111 missing".
Evidence: evidence/platform/platform_translations_1440_approved.png
Suspected area: translation desk header counters  Blocks demo: no

### D-14 [S3] platform - Configuration health - Banner pill inert; intuitive route 404s
Route: /checklist/items (banner), /configuration/health  Viewport: 1440x900
Steps: 1) Click "Configuration health · 1 issue" pill on Items 2) Try /configuration/health directly
Expected: Pill navigates to health console. Actual: Pill click does nothing; /configuration/health = 404. Real route is /checklist/health (via Dashboard Watchlist "Review checklist health").
Evidence: evidence/platform/platform_health_1440_direct.png
Suspected area: health banner routing  Blocks demo: no (use Dashboard Watchlist link)

### D-15 [S3] platform - Audit log - Event dialog metadata is raw JSON; entity id missing for reorder events
Route: /audit-log  Viewport: 1440x900
Steps: 1) Open first event "Document types reordered" 2) Read dialog
Expected: Human-readable metadata; entity identified. Actual: Entity shows "Document type ·" (no id/short code); Metadata is an unformatted raw JSON dump including enum codes ("status": "ACTIVE"). Main fields (Action/Actor/When/Reason) are human-readable.
Evidence: evidence/platform/platform_audit_1440_eventdialog.png
Suspected area: audit event dialog  Blocks demo: no

### D-16 [S3] platform - Phone layouts - Minor clipping/wrapping at 390px
Route: /dashboard, /profile  Viewport: 390x844
Steps: 1) Dashboard at 390 (range toggle) 2) Profile at 390 (Account rows)
Expected: "30D" fully visible; email wraps cleanly. Actual: 30D chip clipped to "3…"; account email wraps mid-word ("platform@truereport.te / st"). Layouts otherwise usable with bottom nav.
Evidence: evidence/platform/platform_dashboard_390.png, evidence/platform/platform_profile_390.png
Suspected area: responsive layout  Blocks demo: no (desktop is demo primary)

### D-17 [S2] workshop - Overview - Literal "{date}" placeholder shown to users
Route: /workshop/overview  Viewport: 1440x900
Steps: Sign in as admin.a@, open Overview.
Expected: "Today, <today's date>" heading (and a capitalized "Jobs on the floor" label).
Actual: Heading reads literally "Today, {date}"; sub-label is lowercase fragment "jobs on the floor". Same on Workshop B overview.
Evidence: evidence/workshop/W-AUTH-01-admin-overview.png
Suspected area: workshop overview i18n/localization (message with {date} arg never substituted).  Blocks demo: no

### D-18 [S2] workshop - Job record - Technician card contradicts vehicle card and leaks a raw UUID
Route: /workshop/jobs/<id>  Viewport: 1440x900
Steps: Open JOB-09842249 (Camry, PLT-99): vehicle card says Technician = Technician A, lower "Technician" card says "Unassigned". Open JOB-4E739F7 (created with assignment): "Technician" card shows raw UUID "01a23108-b9f7-785e-9d5c-3..." with "Created with assignment".
Expected: One consistent technician name everywhere; never an internal ID.
Actual: Contradictory/stale value on seeded job; raw internal UUID on newly created job.
Evidence: evidence/workshop/W-JOB-02-record-scroll.png, evidence/workshop/W-JOB-05-review-state.png
Suspected area: job record "Technician" card binding (assignment event payload instead of technician name/status).  Blocks demo: no

### D-19 [S1] workshop - New job - VIN and odometer are secretly required although the form labels VIN "Optional"
Route: /workshop/jobs/new  Viewport: 1440x900
Steps: New job -> fill only asterisked fields (customer name/phone, make, model, plate), pick inspection + Technician A, Create job.
Expected: Job created (VIN helper text: "Optional - 17 characters if entered"); odometer has no required marker.
Actual: POST /api/v1/workshop/jobs -> 422 JOB_VALIDATION_FAILED: vehicleVin REQUIRED, odometerValue ODOMETER_INVALID. Creation only succeeds after also supplying a 17-char VIN and an odometer value (then JOB-4E739F7 created).
Evidence: evidence/workshop/W-JOB-03-after-create.png, evidence/workshop/W-JOB-03-vin-filled.png
Suspected area: create-job contract vs form requirements (server-side required fields not reflected in UI).  Blocks demo: yes

### D-20 [S2] workshop - New job - Validation failures are silent or collapsed to a generic banner
Route: /workshop/jobs/new  Viewport: 1440x900
Steps: (1) Click Create job on the empty form. (2) Submit D-B3 payload.
Expected: Inline field errors naming the invalid fields (server returns per-field errors).
Actual: (1) Empty submit: no visible feedback at all (no navigation, no messages). (2) Server 422 field errors replaced by generic "Action failed. Try again." banner; values retained but user cannot tell which fields are wrong.
Evidence: evidence/workshop/W-JOB-03-validation.png, evidence/workshop/W-JOB-03-after-create.png
Suspected area: workshop form error mapping (validation envelope ignored).  Blocks demo: yes

### D-21 [S3] workshop - Jobs list - Header count does not follow search/filter
Route: /workshop/jobs?status=ASSIGNED&q=Camry  Viewport: 1440x900
Steps: Jobs -> filter Assigned -> search "Camry" (1 of 2 rows shown).
Expected: Header reflects the filtered result (or is clearly the unfiltered total).
Actual: Header still reads "2 jobs · 0 need review" while only 1 row is displayed.
Evidence: evidence/workshop/W-JOB-01-search-camry.png
Suspected area: jobs list header counts (unfiltered counts reused under q/status).  Blocks demo: no

### D-22 [S2] workshop - Templates builder - Published 30-item template renders as 0 items selected
Route: /workshop/templates/<published-v1-id>  Viewport: 1440x900
Steps: Templates -> open "Comprehensive 30-Point GCC Standard" (Published, v1, listed as 30 items).
Expected: Builder (read-only) shows the template's 30 included items/categories as selected.
Actual: "Selected 0 of 6" categories, every category 0 items, all checkboxes unchecked, "No items selected" panel — the published template looks empty. Fields themselves are correctly read-only (typing test: no change).
Evidence: evidence/workshop/W-TPL-01-version.png, evidence/workshop/W-TPL-01-readonly-test.png
Suspected area: template version detail hydration for published/platform versions in builder.  Blocks demo: no

### D-23 [S3] workshop - Job record / Report - Endless 404 polling for report (and finding_result statuses)
Route: /workshop/jobs/<id> and /workshop/jobs/<id>/report  Viewport: 1440x900
Steps: Open any unpublished job record; watch network traffic.
Expected: Single report-status fetch (or none until a report exists); served status vocabulary.
Actual: Repeated GET /api/v1/workshop/jobs/<id>/report -> 404 in a loop (also GET /reference/statuses/finding_result -> 404). Report page itself correctly shows "Report is not ready."
Evidence: evidence/workshop/W-JOB-07-open-report.png (network log captured during run: dozens of 404s)
Suspected area: report status polling + missing finding_result reference data.  Blocks demo: no

### D-24 [S3] workshop - Unauthorized screen - Wrong-role login lands on generic "Something went wrong"
Route: /unauthorized (workshop app)  Viewport: 1440x900
Steps: On workshop sign-in, submit technician credentials (tech.a@truereport.test).
Expected: Clear "this account cannot use the workshop app" message.
Actual: Redirect to /unauthorized showing "Something went wrong / Use your workshop account." (access is correctly denied, copy misleads).
Evidence: evidence/workshop/W-AUTH-01-tech-rejected.png
Suspected area: workshop unauthorized screen copy/heading reuse of error state.  Blocks demo: no

### D-25 [S3] workshop - Settings - Deutsch selection persists but UI remains English
Route: /workshop/settings  Viewport: 1440x900
Steps: Settings -> select Deutsch -> reload.
Expected: German UI strings (or an honest unavailable state).
Actual: DE checkmark and "Deutsch" header pill persist after reload, but all page strings remain English.
Evidence: evidence/workshop/W-SET-01-deutsch.png
Suspected area: workshop_admin de bundle / locale application (may overlap frozen translation debt).  Blocks demo: no

### D-26 [S2] technician - Item sheet (measurement) - Multi-point measurement item cannot be saved with correct Front Left location: server requires COMPONENT field the UI never shows, save returns 422 and entered data is lost
Route: /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8/items/BRK-PAD-01  Viewport: 390x844
Steps: Open BRK-PAD-01; enter FL 4.0, FR 6.0, RL 5.8, RR 6.2 (band chips Worn/Within specification, Suggested Attention); tap Use; Issue Type Worn; Location FL=Front Left, FR=Front Right, RL=Rear Left, RR=Rear Right; Severity Moderate; add photo+video; tap Save & next.
Expected: Save succeeds (client validation passed, Save enabled), or client blocks save pointing at the missing COMPONENT field.
Actual: PUT items/BRK-PAD-01 -> 422 ITEM_VALIDATION_FAILED errors=[{field:COMPONENT, code:REQUIRED}]. No Component field/chips exist anywhere in the sheet even with Location FL=Front Left selected ([active] Front Left, 'This field is required.' under Location FL). After the 422 the sheet resets: result deselected, all 4 reading textboxes cleared (band chips remain), generic required messages shown. Re-ran after stack restore (outage approx 16:47-17:05) with identical 422 — not outage-related. API progress stayed 1/30, no assessment persisted.
Evidence: evidence/technician/T-ITEM-03-measurement-band.png
Suspected area: client/apps/technician_app item_assessment_logic dependencySatisfied/requiredFor for COMPONENT (dependsOn LOCATION=FRONT_LEFT) vs multi-index LOCATION values (FL/FR/RL/RR) — dependency field hidden in UI but enforced server-side; item_payload/422 handling resets controller state instead of preserving entered values and surfacing fieldErrors on the right field.
Blocks demo: yes

### D-27 [S1] technician - Sync / offline queue - Answers saved offline never sync on reconnect: evidence content PUT 415, answers stuck FAILED, orphan PENDING evidence on server
Route: /sync (also /jobs/:id/items/ENG-FLT-01, TRN-FLU-01)  Viewport: 390x844
Steps: With Playwright context offline (navigator.onLine=false): answer ENG-FLT-01 (No Issue + photo + 6s video, Save & next) and TRN-FLU-01 likewise. Board shows '6 waiting to sync', Sync screen QUEUED 6. Go back online; wait, tap Sync now and Retry all (twice).
Expected: Queue drains automatically (or via Sync now/Retry all) with no duplicates; API shows both assessments COMPLETE with VERIFIED evidence.
Actual: Auto-sync evidence init 201 then content PUT -> 415 (x4). All 6 ops FAILED 'Could not upload yet'. Retry all cleared the 4 evidence ops from the queue but the 2 Inspection answer ops stayed FAILED on every retry; no successful answer PUT is even attempted (only GET evidence 200). Server holds 4 evidence records status PENDING with content GET -> 404 (bytes never stored). Opening the failed item and re-saving online -> PUT 422 'The photo/video/document evidence rules are not met.' API progress remained 1/30 (ENG-OIL only); ENG-FLT-01/TRN-FLU-01 have no assessment.
Evidence: evidence/technician/T-SYN-02-sync-failed-2.png (also evidence/technician/T-SYN-02-offline-board.png, evidence/technician/T-SYN-01-sync-offline-6.png)
Suspected area: offline_store queued blob MIME/content-type lost for IndexedDB persistence -> sync_service evidence content PUT rejected 415; answer op then permanently blocked by unverified evidence with no re-upload path for existing PENDING records. (Online direct uploads of identical files succeed.)
Blocks demo: yes

### D-28 [S3] technician - Item sheet header - Item counter is wrong: section-local/garbage index shown as 'ITEM n OF total'
Route: /jobs/:id/items/BRK-PAD-01 and /jobs/01a235e9-dad5-7c14-8460-b8dc07ecb9f6/items/ENG-BEL-01  Viewport: 390x844
Steps: Open BRK-PAD-01 on Yaris (global item 13 of 30) and ENG-BEL-01 on Camry PLT-99 (only item, 1 of 1).
Expected: Header reads the item's position in the job checklist (e.g. 'ITEM 13 OF 30', 'ITEM 1 OF 1').
Actual: BRK-PAD-01 header 'ITEM 1 OF 30' (section-local sortOrder 1); Camry ENG-BEL-01 header 'ITEM 99 OF 1' (served sortOrder 99). ENG-OIL-01 'ITEM 1 OF 30' is correct only by coincidence.
Evidence: evidence/technician/T-ITEM-03-measurement-band.png (also evidence/technician/T-ITEM-07-readonly-camry.png)
Suspected area: item sheet header uses item.sortOrder as the item number instead of the checklist index.
Blocks demo: no

### D-29 [S3] technician - Item save bar - Save triggers duplicate Save buttons in semantics and a Flutter ticker exception
Route: /jobs/:id/items/BRK-PAD-01  Viewport: 390x844
Steps: Fill BRK-PAD-01 to a valid state (Save & next enabled) and tap Save & next (422 path in D-C1). Repeat observation on the second attempt after stack restore.
Expected: Single Save & next button throughout busy/idle transitions, no framework exceptions.
Actual: Semantics tree shows two 'Save & next' buttons simultaneously (generic + button, incl. [active] duplicate). Console: 'EXCEPTION CAUGHT BY WIDGETS LIBRARY _TorqueButtonState is a SingleTickerProviderStateMixin but multiple tickers were created' at item_save_bar.dart:72 / torque_buttons.dart:54 (_startDots in didUpdateWidget).
Evidence: evidence/technician/T-ITEM-03-measurement-band.png
Suspected area: ui/torque/torque_buttons.dart button state creating a second AnimationController in didUpdateWidget when the save-bar button rebuilds between disabled/busy/idle; item_save_bar.dart Expanded target.
Blocks demo: no

### D-30 [S3] technician - Job board + item sheet (390) - Minor text clipping/overlap at phone width
Route: /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8 and .../items/BRK-PAD-01  Viewport: 390x844
Steps: Open Yaris job board at 390; open BRK-PAD-01 item sheet.
Expected: Section names, customer line and pass-criteria text fully readable without overlap.
Actual: Board tiles clip labels ('Suspension, Steering &', 'Road Test & Dynamic' with no ellipsis/wrap continuation; header customer 'QA Concurren...' truncated). On BRK-PAD-01 (Safety critical badge), the progress-dots strip overlaps the PASS CRITERIA line ('Friction material above 3.0 mm...' struck through by dots). Vehicle cover-photo thumbnail after upload is squeezed into the header row overlapping the customer text.
Evidence: evidence/technician/T-JOB-01-board-390.png (also evidence/technician/T-ITEM-03-measurement-band.png, evidence/technician/T-JOB-04-photo-attached.png)
Suspected area: job tile/header layout constraints (maxLines/clip) at 390; item sheet header stack overlap between dots row and pass-criteria text.
Blocks demo: no

### D-31 [S3] technician - Sync status copy - Failed ops described as 'waiting to sync'; offline board copy tells signed-in user to sign in
Route: /profile and /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8  Viewport: 390x844
Steps: After T-SYN-02 failure (Sync screen: FAILED 2, QUEUED 0) open Profile. Separately go offline on the job board.
Expected: Profile sync row reflects failed state distinctly from queued/waiting; offline banner addresses a signed-in technician (e.g. 'You're offline. Work will sync when you reconnect.').
Actual: Profile shows 'Sync 2 changes' and strip 'Sync 2 waiting to sync' while the Sync screen classifies the same 2 ops as FAILED (0 queued). Offline job board banner reads 'You're offline. Connect to sign in.' although the user is signed in and already working offline.
Evidence: evidence/technician/T-PRF-01-profile-en.png (also evidence/technician/T-SYN-02-sync-failed-2.png)
Suspected area: profile sync row deriving its label from total pending+failed count with waiting copy; offline banner string reuse from sign-in connectivity copy.
Blocks demo: no

### D-32 [S2] workshop - Job record/Review - Assessed count stuck at 0/30 while findings exist (in-progress jobs)
Route: /workshop/jobs/<qa-job>, /workshop/jobs/<qa-job>/review  Viewport: 1440x900
Steps: 1) Technician saves 3 items + defect item on JOB-099C12BF 2) Workshop admin opens job record and Review page
Expected: Review status shows assessed progress (e.g. 4/30) consistent with the Findings list below it.
Actual: Findings list shows saved items with photo/video evidence, but both headers read "0 / 30 assessed · Not scored yet". (Submitted Camry correctly shows 1/1 + 100/100, so the count only populates after submission.)
Evidence: evidence/E2E-11_workshop_qajob_1440.png, evidence/E2E-11_workshop_review_1440.png
Suspected area: workshop job record/review assessed-count derivation for in-progress jobs.  Blocks demo: no (do not narrate the count for in-progress jobs)

### D-33 [S3] technician - Bay at 200% zoom (195px CSS) - Layout breaks with overflow error stripe
Route: /jobs  Viewport: 195x844 (200% zoom equivalent)
Steps: 1) Technician Bay at 390px wide 2) Zoom to 200% (195px CSS viewport)
Expected: Content reflows without clipping or framework overflow errors.
Actual: KPI labels wrap to stacked single letters (J/O/B), "RIGHT OVERFLOWED BY 70 PIXELS" hazard stripe over the LIVE card, content clipped. Platform/workshop at 200% reflow cleanly.
Evidence: evidence/N-04_technician_zoom200_195.png
Suspected area: Torque bay KPI strip/card minimum widths.  Blocks demo: no

### D-34 [S2] all apps - Backend unreachable - No clear error/retry surface except platform sign-in
Route: all  Viewport: 1440x900 / 390x844
Steps: 1) Stop backend (kill :8080) 2) Reload/open each app
Expected: Clear "cannot reach server" error with retry on every app (per brief N-01).
Actual: Platform sign-in shows proper inline error (PASS aspect). Workshop jobs page hangs on skeleton indefinitely with no error or retry affordance. Technician Bay silently serves stale cached jobs with only a sync strip — no server-down indication.
Evidence: evidence/N-01_platform_apidown_1440.png, evidence/N-01_workshop_apidown_1440.png, evidence/N-01_technician_apidown_390.png
Suspected area: workshop/technician data-loading error states.  Blocks demo: no (demo assumes stack up; affects resilience story)
