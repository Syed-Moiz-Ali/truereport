# FULLFLOW.1 plan — module CRUD + propagation edges (sequential)

Tester only. No product-code changes. Evidence per case under `evidence/<edge-id>/`
(Phase 1: `evidence/P1-*`, `evidence/P2-*`, `evidence/P3-*`).
Accounts (pw `Truereport#Local123`): platform@ / admin.a@ / tech.a@ / admin.b@.
Test namespace prefix: `E2E-`. Work online only. API JSON saved where UI is ambiguous.
Known broken (BLOCKED-KNOWN, workaround noted, do not re-litigate): D-B3 VIN+odometer
secretly required on job create (fill them); D-C1 multi-point measurement save
(avoid BRK-PAD-01); D-A3 Tyre Add-band crash (avoid); D-C2 offline evidence sync
(work online only).

## Phase 1 — CRUD matrices
- P1.1 Workshops: create E2E-Workshop (+admin e2e.admin@) / list+search / record / edit / deactivate+reason / reactivate; counts each step.
- P1.2 Checklist items: create E2E item (Basics→Content→Evidence→Fields→Bands→Review) / list+filter / reopen persistence / draft / publish (translation gate) / retire.
- P1.3 Categories: create E2E-CAT / rename / reorder / filter / retire (note translation-gate behaviour).
- P1.4 Option sets: create E2E-SET / add+edit+reorder values / translation link / backend-defined locked assert.
- P1.5 Templates: create E2E-TPL / add categories+items / save draft / create v2 / publish / approve / reject / retire (served only).
- P1.6 Document types: add E2E-DOC (auto code) / edit keeps code / reorder / retire / activate.
- P1.7 Languages: add catalog language / cards+coverage / retire if allowed.
- P1.8 Translation desk: scope tabs / queue filters / approve / edit / reject / bulk dry-run / generate / deep link.
- P1.9 Audit: list / each filter / detail / export CSV+JSON.
- P1.10 Config health: verdict / severity groups / references / Fix routes.
- P1.11 Profile: language switch / password change / sign out.
- P2.1 Jobs: create from template (VIN+odo) / list+filters / record / edit / assign / status actions / review / approve / publish (capture link) / unpublish+reason / rotate / revoke / report+PDF.
- P2.2 Staff: add e2e.tech@ (temp password) / list / member / reset password / disable+reason / reactivate / transfer if offered.
- P2.3 Templates: list sources / open version / clone / draft / publish.
- P2.4 Notifications: list / unread badge / mark read / mark all.
- P2.5 Settings: language/preferences persist after reload.
- P3.1 Bay read-only (KPI vs rows, agenda, done expansion, filters).
- P3.2 Job board (sections, Open next, summary action).
- P3.3 Item assessment: answer / update result / read-only / validation blocks / evidence add-delete / notes rules / single-point measurement.
- P3.4 Evidence: capture, compress, queued chip, viewer, annotate, delete.
- P3.5 Summary: score/grade, blockers, evidence list.
- P3.6 Signature: empty-disabled, draw, undo, clear, submit, confirmation.
- P3.7 Completed: served status, recap, Back to bay.
- P3.8 Sync: counts, retry (online), conflict detail+resolution.
- P3.9 Profile+inbox: language EN<->AR RTL, unread, mark all.
- P3.10 Unauthorized/404.

## Phase 2 — Propagation edges (in order)
- E1 Workshop creation -> workshop login (e2e.admin@, empty jobs, admin role)
- E2 Staff creation -> technician login (e2e.tech@, empty Bay; staff list Active)
- E3 Category -> item -> filtered list (exactly the new item; invisible elsewhere unless published in template)
- E4 Item -> translation approve/generate -> publish -> template builder library shows new label
- E5 Template -> workshop picker -> job checklist contains E2E item -> technician board same label/section
- E6 Snapshot isolation: edit template + publish v2 -> existing job unchanged, new job differs
- E7 Option set value E2E-VAL -> technician sheet offers served options; retired values gone from new jobs
- E8 Evidence rule min photos=2 (defect) -> technician hint, save blocked at 1, allowed at 2
- E9 Measurement band -> technician enters values across bands, chips/suggestion match served bands
- E10 Document type E2E-DOC -> report/publish offers it or PDF uses config (record actual); retire removes
- E11 Language add -> workshop+technician pickers list it, switch flips direction, retire removes
- E12 Translation approve (ar) -> technician Arabic shows approved string after hard refresh
- E13 Staff disable -> technician sign-in rejected; existing session behavior; assigned jobs state
- E14 Assign/reassign E2E job tech.a <-> e2e.tech -> Bay visibility follows; unassigned visible to none
- E15 Technician answers 3 incl defect -> workshop record progress + defect severity
- E16 Marked photo -> workshop record/report evidence + PDF includes it
- E17 Sign-off -> review -> approve -> publish -> public link /r/<token> (incognito render, PDF /r/<token>/pdf, rotate/revoke kill)
- E18 Audit captures E1-E17 actions (actor/entity/humanized action/detail); list missing
- E19 Tenant isolation: admin.b + Workshop B technician cannot see E2E objects anywhere
- E20 Retire guards: category with item / template referenced by job / doc type used by report
- E21 Conflict semantics (best-effort P2): forced conflict diff + resolution really changes state
- E22 Public link lifecycle: rotate kills old, revoke kills link, workshop shows served state

## Phase 3 — Full story (one take, timed) -> DEMO-PATH.md
platform category+item -> translations -> publish item -> template v2 -> workshop job ->
assign -> technician answers/evidence/signs -> workshop review/approve/publish ->
public link -> platform audit trail. Real URLs/accounts/timings.

## Priority if time short
P0 edges: E1 E2 E5 E6 E7 E9 E14 E15 E17 E18 E19. P1: E3 E4 E8 E10 E11 E12 E13 E16 E22. P2: E20 E21.
