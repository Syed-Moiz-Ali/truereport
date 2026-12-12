# DEFECTS — platform (Worker A draft)
Outage note: stack restarted ~16:47–17:05 PKT during this run; P-CHK-06 re-run after restore (see PROGRESS-platform.md). All other FAILs were observed on a responding stack with real data.

### D-A1 [S3] platform - Workshop record - No jobs or activity shown for a workshop with seeded jobs
Route: /workshops/01a23108-b945-7ed8-a7c1-af8c38a8011d (Workshop A)  Viewport: 1440x900
Steps: 1) Workshops list 2) Open Workshop A 3) Check Overview/Staff/Activity tabs
Expected: Job count/list or activity for Workshop A (it has seeded jobs). Actual: Overview shows only staff counts + facility identity; Activity tab says "No workshop activity yet."
Evidence: evidence/platform/platform_workshopA_1440.png, evidence/platform/platform_workshopA_1440_activitytab.png
Suspected area: workshop detail feature  Blocks demo: no

### D-A2 [S2] platform - Dashboard - Active jobs includes Closed; Flow totals contradict breakdown
Route: /dashboard  Viewport: 1440x900
Steps: 1) Open Dashboard (14D) 2) Compare KPI strip vs Jobs-by-status vs Flow card
Expected: Active jobs = Assigned + In Progress; Flow Created/Published totals consistent with deltas. Actual: Active jobs 27 = 17 InProgress + 9 Assigned + 1 Closed; Flow shows Created "0 +32" and Published "0 +2" while chart shows bars and 32 jobs in range. Published reports sublabel "3 of 5 active" also unexplained.
Evidence: evidence/platform/platform_dashboard_1440_login.png
Suspected area: dashboard stats computation  Blocks demo: no (present Jobs-by-status card, avoid narrating Flow totals)

### D-A3 [S1] platform - Item Measurements (Tyre Tread) - Add band crashes the app (Flutter red screen)
Route: /checklist/items/01a2310d-dd04-7710-8473-883fede23dc0/edit (Measurements tab)  Viewport: 1440x900
Steps: 1) Checklist items 2) Open "Tyre Tread Depth (FL, FR, RL, RR)" 3) Create draft 4) Measurements 5) Add band
Expected: Add-band dialog (as on Engine Oil). Actual: Full-screen Flutter assertion crash: DropdownButton value MEASUREMENT must match exactly one item. Reproduced after stack restore (rerun shot).
Evidence: evidence/platform/platform_tyre_1440_bandadd.png, evidence/platform/platform_tyre_1440_bandadd_rerun.png
Suspected area: measurement band dialog field-code dropdown  Blocks demo: yes if touched — screen to avoid: Tyre item Measurements → Add band

### D-A4 [S3] platform - Items/Templates lists - Three identical "In review" filter chips
Route: /checklist/items, /checklist/templates  Viewport: 1440x900
Steps: 1) Open Items 2) Look at status filter row
Expected: One chip per distinct status. Actual: "In review" chip rendered three times in a row (both screens).
Evidence: evidence/platform/platform_checklist_1440.png
Suspected area: status filter chip generation  Blocks demo: no

### D-A5 [S3] platform - Items list - Seeded item name typo "FRINT SUSPENSION SPRING"
Route: /checklist/items  Viewport: 1440x900
Steps: 1) Open Items 2) Read first row
Expected: "FRONT SUSPENSION SPRING". Actual: "FRINT SUSPENSION SPRING" with code FRINT_SUSPENSION_SPRING (v2, Published).
Evidence: evidence/platform/platform_checklist_1440.png
Suspected area: seed data  Blocks demo: no (fix seed or avoid lingering on first row)

### D-A6 [S3] platform - Template builder - Literal "{categories} / {items}" placeholders in pane header
Route: /checklist/templates/01a2310d-dd9a-7b7f-93f9-c9017919b0b8  Viewport: 1440x900
Steps: 1) Open Comprehensive 30-Point GCC Standard 2) Look at right pane header above items
Expected: e.g. "6 categories · 30 items". Actual: Literal text "{categories} categories · {items} items".
Evidence: evidence/platform/platform_template_1440_builder.png
Suspected area: template builder header localisation  Blocks demo: no (do not linger on builder header live)

### D-A7 [S2] platform - Templates index - Version/item counts contradict themselves
Route: /checklist/templates  Viewport: 1440x900 and 390x844
Steps: 1) Open Global templates 2) Compare header vs card (repeat at phone width)
Expected: Consistent counts. Actual: Desktop header "1 published · 0 versions", card "v1 · 1 version · 0 items" for the 30-Point template; phone header says "1 version". Search placeholder also reads "Search items".
Evidence: evidence/platform/platform_templates_1440.png, evidence/platform/platform_templates_390.png
Suspected area: templates index aggregation  Blocks demo: no

### D-A8 [S3] platform - Publish gates - Raw UUIDs and enum codes in translation-blocked dialogs
Route: /checklist/items/{id}/edit (Review & publish), /checklist/templates/{id}, /checklist/categories  Viewport: 1440x900
Steps: 1) Attempt publish of an untranslated item/template/category 2) Read blocked dialog
Expected: Human-readable entity names + statuses. Actual: Lines like "ITEM · 01a269f5-def8-… · label · es / MISSING", "TEMPLATE · 01a2310d-… · name · fr / PENDING_REVIEW".
Evidence: evidence/platform/platform_item_1440_publishattempt.png, evidence/platform/platform_template_1440_publishattempt.png
Suspected area: translation gate error presentation  Blocks demo: no (gate itself works correctly)

### D-A9 [S2] platform - Categories - Rename blocked by translation gate; draft categories cannot be deleted
Route: /checklist/categories  Viewport: 1440x900
Steps: 1) Add category CAT-QA "W-QA Category" (saves as Draft) 2) Edit name → "W-QA Category Renamed" 3) Save
Expected: Rename persists. Actual: Save pops "Translation review required" dialog; rename not persisted. Draft row actions are eye/pencil/publish-check only — no delete/retire, and publish is gate-blocked, so the QA draft category is stuck in data.
Evidence: evidence/platform/platform_categories_1440_renamed.png, evidence/platform/platform_categories_1440_checkaction.png
Suspected area: category edit/publish flow  Blocks demo: no (avoid renaming categories live; CAT-QA Draft leftover may need DB cleanup)

### D-A10 [S3] platform - Languages - Add-language dialog overflows (2221px hazard stripe)
Route: /profile/languages  Viewport: 1440x900
Steps: 1) Languages 2) Add language 3) View dialog unfiltered
Expected: Scrollable catalog inside dialog. Actual: Flutter "BOTTOM OVERFLOWED BY 2221 PIXELS" hazard stripe across dialog; Cancel/Add buttons overlap list rows. Searching (e.g. "Urdu") masks it.
Evidence: evidence/platform/platform_languages_1440_add.png
Suspected area: add-language dialog layout  Blocks demo: no (search-before-show workaround)

### D-A11 [S3] platform - Report document types - Editing a Draft flips it to Retired
Route: /reports/document-types  Viewport: 1440x900
Steps: 1) Add "W-QA Document Report" (Draft) 2) Pencil edit label 3) Save
Expected: Label updated, Draft status kept, code kept. Actual: Label updated and code kept (W_QA_DOCUMENT_REPORT), but status pill changed Draft → Retired. New type also initially shares "#5" numbering with Tyre Alignment.
Evidence: evidence/platform/platform_doctypes_1440_edited.png, evidence/platform/platform_doctypes_1440_created.png
Suspected area: document-type edit save  Blocks demo: no

### D-A12 [S3] platform - Report document types - Raw AppFailure banner on blocked activate
Route: /reports/document-types  Viewport: 1440x900
Steps: 1) Click green-check (publish/activate) on a Draft/Retired type 2) Read banner
Expected: Human message (as elsewhere: "Translation review required…"). Actual: Red banner "AppFailure(code: TRANSLATION_REVIEW_REQUIRED, messageKey: error.translation.reviewRequired)".
Evidence: evidence/platform/platform_doctypes_1440_activate.png
Suspected area: error mapping for document-type publish  Blocks demo: no

### D-A13 [S3] platform - Translation desk - Header approved count stale after Approve
Route: /configuration/translations?lang=ar&scope=content  Viewport: 1440x900
Steps: 1) Approve a pending string 2) Compare header vs chips/snackbar
Expected: Header "305 of 416 approved" increments. Actual: Chips move (Pending 5→4, Reviewed 300→301, snackbar "Translation approved") but header stays "305 of 416 approved · 111 missing".
Evidence: evidence/platform/platform_translations_1440_approved.png
Suspected area: translation desk header counters  Blocks demo: no

### D-A14 [S3] platform - Configuration health - Banner pill inert; intuitive route 404s
Route: /checklist/items (banner), /configuration/health  Viewport: 1440x900
Steps: 1) Click "Configuration health · 1 issue" pill on Items 2) Try /configuration/health directly
Expected: Pill navigates to health console. Actual: Pill click does nothing; /configuration/health = 404. Real route is /checklist/health (via Dashboard Watchlist "Review checklist health").
Evidence: evidence/platform/platform_health_1440_direct.png
Suspected area: health banner routing  Blocks demo: no (use Dashboard Watchlist link)

### D-A15 [S3] platform - Audit log - Event dialog metadata is raw JSON; entity id missing for reorder events
Route: /audit-log  Viewport: 1440x900
Steps: 1) Open first event "Document types reordered" 2) Read dialog
Expected: Human-readable metadata; entity identified. Actual: Entity shows "Document type ·" (no id/short code); Metadata is an unformatted raw JSON dump including enum codes ("status": "ACTIVE"). Main fields (Action/Actor/When/Reason) are human-readable.
Evidence: evidence/platform/platform_audit_1440_eventdialog.png
Suspected area: audit event dialog  Blocks demo: no

### D-A16 [S3] platform - Phone layouts - Minor clipping/wrapping at 390px
Route: /dashboard, /profile  Viewport: 390x844
Steps: 1) Dashboard at 390 (range toggle) 2) Profile at 390 (Account rows)
Expected: "30D" fully visible; email wraps cleanly. Actual: 30D chip clipped to "3…"; account email wraps mid-word ("platform@truereport.te / st"). Layouts otherwise usable with bottom nav.
Evidence: evidence/platform/platform_dashboard_390.png, evidence/platform/platform_profile_390.png
Suspected area: responsive layout  Blocks demo: no (desktop is demo primary)
