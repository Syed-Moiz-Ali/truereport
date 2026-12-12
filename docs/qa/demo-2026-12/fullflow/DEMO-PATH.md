# DEMO-PATH — Phase 3 full story (rehearsed FULLFLOW.1, 2026-12-13)

## Honest headline

The complete chain **was executed end-to-end twice** (job1 1-item template,
job2 2-item template): create objects -> publish item -> template -> job ->
assign -> technician evidence/assess/sign -> workshop approve/publish ->
public link + PDF -> audit. One leg is **blocked in a single-admin
deployment**: platform template *approval* (maker-checker needs a second
platform admin, which cannot be created via UI/API — D-FF-02). The rehearsal
therefore used a **workshop-source template** for the job legs and shows the
platform template sitting at "Pending approval" — which is itself a truthful
demo beat ("four-eyes approval"). Do not promise live platform-template
publishing on Monday unless a second platform admin is seeded beforehand.

Cleanup at the end of FULLFLOW.1 retired the E2E template/item/docs and
revoked both job links, so Monday needs either a fresh 20-minute recreation
(Path A timings per segment below) or the short safe path (Path B). Seeded
data (Camry JOB-09842249 Published + PDF from demo QA) still exists.

## Path A — Full recreation (~20 min human-paced; API chain itself ~2s)

Accounts (password `Truereport#Local123` all): platform@truereport.test ·
admin.a@truereport.test · tech.a@truereport.test / new e2e.tech@ (create in
segment 4). URLs: platform http://127.0.0.1:8143 · workshop :8144 ·
technician :8145 (390px) · public reports http://127.0.0.1:8080/r/<token>.

| # | Min | Where | Do (exact sequence that worked) | Show |
|---|---|---|---|---|
| 1 | 0–3 | Platform :8143 | Workshops → New workshop "E2E-Workshop" (contact email = first-admin sign-in + temp password) — or open existing record | List 4->5, record with 1 admin |
| 2 | 3–8 | Platform Checklist | Categories → create E2E-CAT; Items → Add item E2E-ITEM-01 in it (Basics: unit mm, standard). Issue fields incl. a SELECT on ISSUE_TYPE; Measurements bands 0–20 pass / >20 defect; Evidence DEFECT min 2 photos | Item DRAFT, steps persisted on reopen |
| 3 | 8–13 | Platform | Publish attempt -> translation gate dialog. Translation desk (/configuration/translations?lang=ar&scope=content) -> write+approve es/fr/ar for label/instruction/standardSpec, then each issue-field label (gate reveals one group per attempt — D-FF-04) -> republish until Published. Templates -> create E2E-TPL, add category+item, Publish request | **Pending approval screen (stop here honestly)** — "a second platform admin approves" (D-FF-02) |
| 4 | 13–15 | Workshop :8144 (admin.a) | Staff -> add E2E Tech (temp password). Templates -> create "E2E-WorkshopTemplate", add E2E item (+ optionally Engine Oil for v2), Publish (no maker-checker) | Picker now offers it (itemCount 1) |
| 5 | 15–17 | Workshop | Jobs -> New job: customer E2E-Customer, Toyota Land Cruiser 2024, **VIN 1HGCM82633A004352 + odometer filled** (D-B3), plate E2E-001, template E2E-WorkshopTemplate, assign E2E Tech -> Create (JOB-4BE94E43 in rehearsal) | Job DRAFT/ASSIGNED in list |
| 6 | 17–22 | Technician :8145 390px (e2e.tech) | Bay -> job -> Accept -> open E2E item: enter measurement **25** (Defect band chip), Defect Found + Issue Type/Location/Component/Severity, attach **2 photos + 1 video** (video always required — D-FF-03), save; then change to **12** -> No Issue, save (update) | Band chips/suggestion flip; "2 photos required" blocks at 1 photo |
| 7 | 22–24 | Technician | Summary (100/A or 75/C with 2 items) -> draw signature -> Sign off / Complete | Completed confirmation, Back to bay |
| 8 | 24–27 | Workshop | Open job -> Review (findings + evidence counts; note pre-submission count quirk D-FF-07 if shown early) -> Approve -> Consent -> Publish | Status Approved -> Published |
| 9 | 27–29 | Browser (no login) | Open public link http://127.0.0.1:8080/r/<token> (issued URL host may read `localhost` — D-FF-12) -> Download PDF | Vehicle, grade, checks 2/2, evidence; PDF matches |
| 10 | 29–30 | Platform | Audit log (/audit-log) -> newest Job events for the job | Created/accepted/result/signed/completed/approved/published trail |

Buffer: segments 3 and 6 are the variable ones (~5 min each). Cut segment 3's
template beat first if running long; segment 9 PDF can be shown from the
already-downloaded file.

## Path B — Shortest honest Monday path (~6 min, no blocked legs)

1. (2 min) Platform Dashboard + Audit log newest events + Config health (1 known translations error) — `evidence/P1.9/ui_audit_log_1440.png` if stack is down.
2. (2 min) Workshop Jobs -> open published job, Findings/evidence + Download PDF (seeded Camry JOB-09842249 or a fresh job from Comprehensive 30-Point template with VIN+odometer filled).
3. (2 min) Technician Bay (tech.a) -> open an in-progress job item online with photo+video -> workshop record updates. **Stay online; avoid multi-point items (D-C1) and Tyre Add-band (D-A3).**

## Do NOT show live Monday

- Platform template Publish->Approve as a completable action (blocked, D-FF-02) — show Pending approval only.
- Offline sync (known D-C2), BRK-PAD-01 multi-point save (D-C1), Tyre Measurements Add band (D-A3).
- Workshop deactivation as an access kill (admin sign-in still works, D-FF-01).
- Sync conflict resolution (no conflict is raised — D-FF-11/E21 FAIL).
- Pre-submission workshop assessed/evidence counts (D-FF-07) — narrate only submitted-state numbers.

## Rehearsal artifacts

evidence/E17/ (approve/publish/public-link JSON + public_report.pdf +
ui_public_report_job2_1440.png), evidence/PHASE3/ (job2 chain incl. timing),
evidence/E6/ (snapshot isolation), evidence/P1.9/ui_audit_log_1440.png,
evidence/E12/ui_tech_job2_board_arabic3_390.png (Arabic consumer).
