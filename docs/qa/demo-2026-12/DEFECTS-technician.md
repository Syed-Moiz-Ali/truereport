# Technician defects — demo run 2026-12-12

Jobs: Yaris JOB-045D7EC7 (01a23817-8b5a-74a0-9ca3-7095ba9f14f8), Camry PLT-99 JOB-09842249 (01a235e9-dad5-7c14-8460-b8dc07ecb9f6). Viewports 390x844 primary (1024 secondary where noted).

### D-C1 [S2] technician - Item sheet (measurement) - Multi-point measurement item cannot be saved with correct Front Left location: server requires COMPONENT field the UI never shows, save returns 422 and entered data is lost
Route: /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8/items/BRK-PAD-01  Viewport: 390x844
Steps: Open BRK-PAD-01; enter FL 4.0, FR 6.0, RL 5.8, RR 6.2 (band chips Worn/Within specification, Suggested Attention); tap Use; Issue Type Worn; Location FL=Front Left, FR=Front Right, RL=Rear Left, RR=Rear Right; Severity Moderate; add photo+video; tap Save & next.
Expected: Save succeeds (client validation passed, Save enabled), or client blocks save pointing at the missing COMPONENT field.
Actual: PUT items/BRK-PAD-01 -> 422 ITEM_VALIDATION_FAILED errors=[{field:COMPONENT, code:REQUIRED}]. No Component field/chips exist anywhere in the sheet even with Location FL=Front Left selected ([active] Front Left, 'This field is required.' under Location FL). After the 422 the sheet resets: result deselected, all 4 reading textboxes cleared (band chips remain), generic required messages shown. Re-ran after stack restore (outage approx 16:47-17:05) with identical 422 — not outage-related. API progress stayed 1/30, no assessment persisted.
Evidence: evidence/technician/T-ITEM-03-measurement-band.png
Suspected area: client/apps/technician_app item_assessment_logic dependencySatisfied/requiredFor for COMPONENT (dependsOn LOCATION=FRONT_LEFT) vs multi-index LOCATION values (FL/FR/RL/RR) — dependency field hidden in UI but enforced server-side; item_payload/422 handling resets controller state instead of preserving entered values and surfacing fieldErrors on the right field.
Blocks demo: yes

### D-C2 [S1] technician - Sync / offline queue - Answers saved offline never sync on reconnect: evidence content PUT 415, answers stuck FAILED, orphan PENDING evidence on server
Route: /sync (also /jobs/:id/items/ENG-FLT-01, TRN-FLU-01)  Viewport: 390x844
Steps: With Playwright context offline (navigator.onLine=false): answer ENG-FLT-01 (No Issue + photo + 6s video, Save & next) and TRN-FLU-01 likewise. Board shows '6 waiting to sync', Sync screen QUEUED 6. Go back online; wait, tap Sync now and Retry all (twice).
Expected: Queue drains automatically (or via Sync now/Retry all) with no duplicates; API shows both assessments COMPLETE with VERIFIED evidence.
Actual: Auto-sync evidence init 201 then content PUT -> 415 (x4). All 6 ops FAILED 'Could not upload yet'. Retry all cleared the 4 evidence ops from the queue but the 2 Inspection answer ops stayed FAILED on every retry; no successful answer PUT is even attempted (only GET evidence 200). Server holds 4 evidence records status PENDING with content GET -> 404 (bytes never stored). Opening the failed item and re-saving online -> PUT 422 'The photo/video/document evidence rules are not met.' API progress remained 1/30 (ENG-OIL only); ENG-FLT-01/TRN-FLU-01 have no assessment.
Evidence: evidence/technician/T-SYN-02-sync-failed-2.png (also evidence/technician/T-SYN-02-offline-board.png, evidence/technician/T-SYN-01-sync-offline-6.png)
Suspected area: offline_store queued blob MIME/content-type lost for IndexedDB persistence -> sync_service evidence content PUT rejected 415; answer op then permanently blocked by unverified evidence with no re-upload path for existing PENDING records. (Online direct uploads of identical files succeed.)
Blocks demo: yes

### D-C3 [S3] technician - Item sheet header - Item counter is wrong: section-local/garbage index shown as 'ITEM n OF total'
Route: /jobs/:id/items/BRK-PAD-01 and /jobs/01a235e9-dad5-7c14-8460-b8dc07ecb9f6/items/ENG-BEL-01  Viewport: 390x844
Steps: Open BRK-PAD-01 on Yaris (global item 13 of 30) and ENG-BEL-01 on Camry PLT-99 (only item, 1 of 1).
Expected: Header reads the item's position in the job checklist (e.g. 'ITEM 13 OF 30', 'ITEM 1 OF 1').
Actual: BRK-PAD-01 header 'ITEM 1 OF 30' (section-local sortOrder 1); Camry ENG-BEL-01 header 'ITEM 99 OF 1' (served sortOrder 99). ENG-OIL-01 'ITEM 1 OF 30' is correct only by coincidence.
Evidence: evidence/technician/T-ITEM-03-measurement-band.png (also evidence/technician/T-ITEM-07-readonly-camry.png)
Suspected area: item sheet header uses item.sortOrder as the item number instead of the checklist index.
Blocks demo: no

### D-C4 [S3] technician - Item save bar - Save triggers duplicate Save buttons in semantics and a Flutter ticker exception
Route: /jobs/:id/items/BRK-PAD-01  Viewport: 390x844
Steps: Fill BRK-PAD-01 to a valid state (Save & next enabled) and tap Save & next (422 path in D-C1). Repeat observation on the second attempt after stack restore.
Expected: Single Save & next button throughout busy/idle transitions, no framework exceptions.
Actual: Semantics tree shows two 'Save & next' buttons simultaneously (generic + button, incl. [active] duplicate). Console: 'EXCEPTION CAUGHT BY WIDGETS LIBRARY _TorqueButtonState is a SingleTickerProviderStateMixin but multiple tickers were created' at item_save_bar.dart:72 / torque_buttons.dart:54 (_startDots in didUpdateWidget).
Evidence: evidence/technician/T-ITEM-03-measurement-band.png
Suspected area: ui/torque/torque_buttons.dart button state creating a second AnimationController in didUpdateWidget when the save-bar button rebuilds between disabled/busy/idle; item_save_bar.dart Expanded target.
Blocks demo: no

### D-C5 [S3] technician - Job board + item sheet (390) - Minor text clipping/overlap at phone width
Route: /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8 and .../items/BRK-PAD-01  Viewport: 390x844
Steps: Open Yaris job board at 390; open BRK-PAD-01 item sheet.
Expected: Section names, customer line and pass-criteria text fully readable without overlap.
Actual: Board tiles clip labels ('Suspension, Steering &', 'Road Test & Dynamic' with no ellipsis/wrap continuation; header customer 'QA Concurren...' truncated). On BRK-PAD-01 (Safety critical badge), the progress-dots strip overlaps the PASS CRITERIA line ('Friction material above 3.0 mm...' struck through by dots). Vehicle cover-photo thumbnail after upload is squeezed into the header row overlapping the customer text.
Evidence: evidence/technician/T-JOB-01-board-390.png (also evidence/technician/T-ITEM-03-measurement-band.png, evidence/technician/T-JOB-04-photo-attached.png)
Suspected area: job tile/header layout constraints (maxLines/clip) at 390; item sheet header stack overlap between dots row and pass-criteria text.
Blocks demo: no

### D-C6 [S3] technician - Sync status copy - Failed ops described as 'waiting to sync'; offline board copy tells signed-in user to sign in
Route: /profile and /jobs/01a23817-8b5a-74a0-9ca3-7095ba9f14f8  Viewport: 390x844
Steps: After T-SYN-02 failure (Sync screen: FAILED 2, QUEUED 0) open Profile. Separately go offline on the job board.
Expected: Profile sync row reflects failed state distinctly from queued/waiting; offline banner addresses a signed-in technician (e.g. 'You're offline. Work will sync when you reconnect.').
Actual: Profile shows 'Sync 2 changes' and strip 'Sync 2 waiting to sync' while the Sync screen classifies the same 2 ops as FAILED (0 queued). Offline job board banner reads 'You're offline. Connect to sign in.' although the user is signed in and already working offline.
Evidence: evidence/technician/T-PRF-01-profile-en.png (also evidence/technician/T-SYN-02-sync-failed-2.png)
Suspected area: profile sync row deriving its label from total pending+failed count with waiting copy; offline banner string reuse from sign-in connectivity copy.
Blocks demo: no
