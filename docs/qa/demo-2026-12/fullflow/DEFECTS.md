# DEFECTS — FULLFLOW.1 (new findings only; known D-A3/D-B3/D-C1/D-C2 not re-reported)

Severity: S1 demo-blocker/wrong-data, S2 broken flow with workaround, S3 cosmetic/robustness.

### D-FF-01 [S2] platform/auth — Workshop admin can still sign in while workshop is DISABLED
Repro: P1.1 deactivate E2E-Workshop (reason) -> POST /auth/login e2e.admin@ -> HTTP 200 with tokens (workshop jobs access with that token not retested while disabled).
Evidence: P1.1/08b_login_deactivated.json. Demo impact: low (deactivation looks effective in lists; sign-in misleading).

### D-FF-02 [S1 for platform publishing] platform/templates — Template approval unreachable with a single platform admin
Repro: create template -> publish request (PENDING_APPROVAL) -> approve by proposer 409 MAKER_CHECKER_SELF_APPROVAL -> create second platform admin via POST /platform/users role=PLATFORM_ADMIN 400 INVALID_ROLE (WorkshopRole enum = WORKSHOP_ADMIN/TECHNICIAN only). Only seeded platform admin is platform@ (DevDataInitializer).
Evidence: P1.5/08-12, E5/01. Impact: HIGH for E5/Phase-3 platform leg — a platform admin can never publish a new platform template in a single-admin deployment; workshop-source templates publish without maker-checker (workaround used).

### D-FF-03 [S2] technician/evidence-rules — Rule minVideos=0 is ignored; ≥1 video always required
Repro: E2E item evidence rule DEFECT minPhotos=2/minVideos=0 -> defect save with 3 verified photos still 422 EVIDENCE_RULE_NOT_MET; succeeds only after adding 1 video. Server `requirements()` defaults videos=1 and Math.max()es with the rule.
Evidence: E8/, P3.3/06 vs 08. Impact: platform-set video rules below 1 cannot be honoured; technicians forced to shoot video.

### D-FF-04 [S2] platform/translations — Publish gate reveals only the first missing translation group per attempt
Repro: publish E2E item -> 409 listing only ITEM es/fr/ar (3 fields x 3 langs), fix -> next attempt lists only first ISSUE_FIELD, etc. Required 27 authored writes across 7 publish attempts, discoverable only iteratively.
Evidence: P1.2/08,09,publish_loop1-6, E4/. Impact: item/template publishing via UI is a long trial-and-error loop.

### D-FF-05 [S2] platform/master — Create-time translations beyond English are not served for categories/items
Repro: create category with translations{name:{en,ar,de,es,fr}} -> DTO translations.name = {en} only, nameAr = English text. Item create with full translations -> publish gate reports es/fr/ar MISSING (desk units text=null). Content must be re-authored via desk write API/UI.
Evidence: P1.3/01, P1.2/01b, E4/units_*, E12 board (E2E-Category stays English in Arabic tech app). Impact: authoring in other languages at creation silently ineffective.

### D-FF-06 [S3] platform/languages — Code-only language add creates wrong direction/native name
Repro: POST /languages {code:"fa"} -> LIVE, direction=ltr, nativeName="fa" (catalog: RTL). Picker shows "fa / FA / LTR". Full payload {nativeName,direction} works correctly (he -> RTL preserved).
Evidence: P1.7/02-04, E11/03, E11/ui_tech_language_picker_390.png.

### D-FF-07 [S2] workshop/review — Pre-submission review counts stuck at zero
Repro: technician saves assessment (summary itemsAssessed=1) -> workshop review still itemsAssessed=0, evidencePhotos=0, evidenceVideos=0 (evidence list itself present). After completion/submission counts become correct (1/1, 3 photos/1 video).
Evidence: E15/04,07 vs E17/01, P2.1/ui_job2_record_1440.png. Same family as prior D-32.

### D-FF-08 [S3] platform/audit — Search by job reference misses most events
Repro: GET audit-events?search=JOB-44BCB545 -> only JOB_CREATED. Assessment/sign/publish events carry entity UUID/metadata without the reference string, so reference search is incomplete (UI entity column also shows truncated UUID, not reference).
Evidence: E18/audit_sweep.json, P1.9/ui_audit_log_1440.png.

### D-FF-09 [S3] platform/documents — Document-type create requires explicit code (no auto-code via API)
Repro: POST without code -> 422 CODE_REQUIRED (brief expected auto-generated code). With code=E2E-DOC works; edit keeps code; retire works but existing job document lists still include the retired type (frozen).
Evidence: P1.6/01 vs 05, E20/04-05.

### D-FF-10 [S3] platform/master — Category cannot be retired after its items are retired (leftover)
Repro: E2E-CAT retire 409 CATEGORY_IN_USE both before and after retiring its only item. Item still references category; no move-out path for retired items. E2E-CAT remains ACTIVE (prior run's CAT-QA was likewise undeletable).
Evidence: E20/01,08.

### D-FF-11 [S2] technician/sync — Stale-baseVersion sync mutation applied without conflict
Repro: ENG-OIL saved serverRevision=1; POST /sync mutation baseVersion=0 result=ATTENTION... -> 200 applied, serverRevision=2, conflicts=[]. Expected conflict diff/resolution (E21 FAIL).
Evidence: E21/03-04, P3.3/job2_engoil_noissue_nonotes.

### D-FF-12 [S3] platform/reports — Public URL host is `localhost`, not the deployment host
Repro: publish returns publicUrl http://localhost:8080/r/<token> while app/API are accessed via 127.0.0.1. Token itself works on both hosts.
Evidence: E17/08-09.

### D-FF-13 [S3] technician/board — Completed-job board item rows do not open the read-only item sheet
Repro: job2 completed/published board (read-only) -> tap "E2E-Item Alpha" row (multiple coordinates/waits) -> no navigation; Summary expansions are the working read path.
Evidence: P3.2/ui_tech_job2_board_390.png, P3.3/ui_tech_item_readonly*.png (unchanged board), P3.5/ui_tech_summary_expanded_390.png.

### Tester-error notes (not defects)
- Item create without `sampleData` -> 400 "Failed to read request" (primitive boolean); UI-shaped payload works.
- Category rename with stale translations.name.en -> 200 unchanged (payload must carry new en text).
- Template PUT items with workshop shape {masterItemVersionId} on platform endpoint silently ignored (platform shape is {categoryId,itemVersionId,included}); publish then 422 TEMPLATE_ITEMS_REQUIRED.
- Evidence init: PNG mime rejected for PHOTO, GALLERY source invalid, capturedAt must be in job window, width/height required, video duration must be 5–10s — all enforced with coded errors.
- RevokeLinkRequest requires reasonCode enum (PRIVACY/SECURITY/LEGAL/CUSTOMER_REQUEST/OTHER); {} -> 400, unknown code -> 422.
