Status: DRAFT, last updated 2026-12-11

# Enterprise Technician Application — Job & Inspection Experience (Initiative T0–T8, PROPOSED)

Founder brief (2026-12-11): one shared inspection engine for workshop-assigned
and technician-created jobs; fix data-loss/skip/score defects; dynamic fields
without hardcoded conventions; offline-first reliability. **Integrates with JC
cards (technician-job-creation.md) — no duplicate self-created-job work.**
Read with `logic-spec-technician-app.md`, `categories-items-redesign.md` (C),
`option-sets-redesign.md` (O), `reports-documents-redesign.md` (R).

## 1. Verified current state & defects

**Workflows today:** Assigned only (create exists solely in workshop app);
technician accepts/declines (`TechnicianInspectionService.java:501-546`),
vehicle-photo gate, item execution, summary→signature→complete→PENDING_REVIEW.
Self-created jobs: none (JC-01..06 designed, M1).

**Verified defects (T1 targets):**
1. **Data loss by design:** NUMBER/TEXT edits *deliberately do not arm autosave*
   ("legacy parity", `item_assessment_controller.dart:216-218`); autosave arms only
   on result/option/multi/evidence changes (`:145,173,195,205`). Leaving the item
   screen loses numeric/text edits silently.
2. **Skip is fake:** `skip()` sets an in-memory bool only — "host performs
   navigation (no payload)" (`item_assessment_controller.dart:365-366`,
   `item_sheet_form.dart:273-274`); nothing persists, item remains unfinished.
3. **Hardcoded field conventions:** `finding_note.dart:35,46-69` (ordering +
   labels for LOCATION/COMPONENT/ISSUE_TYPE/DTC_COUNT/DTC_CODE, excludes
   SEVERITY/MEASUREMENT), `item_assessment_controller.dart:176-180` (SEVERITY
   auto-select), `item_assessment_logic.dart:351` + `item_form_services.dart:134`
   (MEASUREMENT special-casing), `item_report_line.dart:12,19-20` (label map).
4. **Score duality:** band default score applied on result select
   (`item_assessment_controller.dart:186-189`), manual override via `setScore`
   (`:192`, `scoreManuallyEdited` reset `:171`); server recomputes at complete —
   client/server consistency rules undocumented (T-03).
5. **Sync:** conflict ops skipped forever until manual resolution
   (`sync_service.dart:31-34`); re-saving an item can reset op state (verify in T-04 —
   `markCleanAssessmentReceived` path `:117`); no persisted backoff (T-G4);
   connectivity auto-flush exists (bay/assessment listeners, Part 2b resolution).
6. **Storage:** uploaded evidence blobs accumulate (no eviction — G-17);
   sign-out does not wipe Drift (T-G1, fixed in M1-11/JC-05).

## 2. Target experience

**Home (T5):** active workshop chip + switcher entry (M1), Create New Inspection
(if JC permission), assigned + self-created in ONE list (origin badge only),
In-progress group first with "next unfinished" shortcut, sync badge (pending/
failed/conflict counts exist today), failures surfaced not buried.
**Assignment:** contextual sheet (not full-screen invitation) with Accept/Decline;
self-created bypass accept entirely (ACCEPTED at create, JC-02). Explicit
**Start Inspection** action sets IN_PROGRESS + started_at server-side
(today: status moves implicitly — exact accept-store semantics read in T-08 card;
duplicate starts idempotent, revoked assignment → 404 refresh).
**Board:** progress ring per category from snapshot, attention/evidence-missing
badges, next-unfinished navigation, blocker list linking to exact item.
All content derived from pinned snapshot — zero hardcoded categories/disciplines.

## 3. Execution model (T3/T4)

Fields render from configuration: input type + option set + unit + bands +
evidence rules (C-initiative). Presets (Visual/Measurement/Functional/Checklist)
are config subsets (§5 of C-doc). **Field-role metadata replaces magic codes:**
issue-field config gains explicit role tags (SEVERITY/MEASUREMENT/LOCATION/
COMPONENT/ISSUE_TYPE/DTC are *roles* assigned at authoring, seeded defaults for
existing fields) — client logic keys on role+type, never on code strings;
migration maps existing codes to roles, snapshot format unchanged (codes stable).

**Measurements:** multiple numeric fields per item; band matching by field+unit
(C4-01 field-scoped bands); ±values and precision per field config; points are
labels (FL/FR/RL/RR…custom) over value indexes — no four-corner restriction in
code (verify no index-count assumptions in T-07 read); before/after = separate
fields/indexes; derived result per measurement stored (existing `:647-655`);
overall item result stays technician-selected (no aggregation engine, Q129 stands).

**Disciplines** (Battery/Electrical/Tyre/Pre-Drive/Road/Post-Drive) execute as
ordinary configured items (C4 starter content) — no discipline modules, no
hardware integrations (manual entry; Q127 stands).

## 4. Integrity fixes (T1 — before T5 polish)

- **T-01 Skip/N-A states:** persisted per-item state machine
  (NOT_DONE → SKIPPED_TEMP / NOT_APPLICABLE / UNABLE_TO_INSPECT with reason),
  config-gated (mandatory/safety items cannot skip), survives restart+sync
  (op payload), completion blockers distinguish states. Rename today's Skip
  button honestly until shipped ("Next unfinished" if it only navigates).
- **T-02 Autosave:** arm autosave on text/numeric too (remove legacy-parity hole),
  debounce 800ms to Drift `dynamic_assessments` (existing table), save-on-exit,
  discard confirmation when dirty, crash recovery = rehydrate from Drift row.
- **T-03 Score consistency:** one documented rule — derived band score is
  suggestion; manual override requires reason when safety-critical; server
  complete() recomputes and *rejects* mismatched client scores beyond tolerance
  (exact tolerance decided in card; today server silently recomputes).

## 5. Offline & sync (T2, extends M1-11/JC-05)

Drift stays ad-hoc SQL until M1-11 v2 (columns + offline_jobs); evaluate proper
Drift schema classes during M1-11 (file-size/maintainability evidence decides —
Q134). Improvements: persisted backoff (next_attempt_at), conflict ops never
reset by re-save (state machine guard), per-item sync indicators
(LOCAL/SYNCING/SYNCED/FAILED/CONFLICT from op states), blob cleanup only after
server RECEIVED + hash verify (existing dedupe `sync_service.dart:130-134`),
device quota with oldest-synced eviction (G-17), sign-out wipe only on account
change (never branch switch — Part 2 decision stands).

## 6. Evidence UX (T5/T7 with R-initiative)

Unified capture sheet already exists (`evidence_capture_sheet`); T-08 aligns
vehicle/item/document flows: required-vs-done counts per item (evidence rules),
compression (existing), previews, retry, DOCUMENT visible in workshop review
(R2-01) and customer report only when shared (R2-02). Road-test items: evidence
rules must not demand captures while driving (C4-01 validation).

## 7. Completion, approval, scaffolding

Backend-authoritative completion validation (existing summary blockers incl.
signature — signature *policy* per template/org is Q131; today signature is a
blocker in summary flow). Safety-critical findings never block *recording* a
failed inspection; they block road-test *stage progression* only where template
stage gates exist (Q128). Approval/publish unchanged (workshop review → R-initiative
single report). Direct technician publishing: **not** in this initiative (maker-checker preserved).

## 8. UI system (T5)

Consolidate on existing Pit kit (no new design system): large targets already
present; work = home/board/item screens against §2/§9 above, RTL via L-initiative,
brand via M4 tokens. Navigation simplification: bay home + board + item sheet are
the spine; sync/inbox remain secondary (existing routes kept).

## 9. Phases & cards (PROPOSED, no duplicates of JC/M1/M2 cards)

| ID | Phase | Scope | Depends on |
|---|---|---|---|
| T0-01 | T0 | Baseline defect tests (skip loss, autosave hole, score mismatch fixtures) | — |
| T-01 | T1 | Persisted skip/N-A/unable states + completion-blocker semantics | T0-01 |
| T-02 | T1 | Autosave text/numeric + exit protection + crash recovery | T0-01 |
| T-03 | T1 | Score consistency rule (client/server) | T0-01 |
| T-04 | T2 | Sync reliability: persisted backoff, conflict preservation, per-item indicators | M1-11 |
| T-05 | T2 | Storage lifecycle: quota, eviction, post-confirm cleanup | M1-11 |
| T-06 | T3 | Field-role metadata replaces magic codes (+seed mapping) | C4-01 |
| T-07 | T3 | Dynamic measurement execution (field-scoped bands, points, precision) | C4-01, T-06 |
| T-08 | T5 | Home/board/start-flow redesign (assignment sheet, explicit Start) | JC-06, M1-06 |
| T-09 | T5 | Evidence UX unification (vehicle/item/document states) | R2-01 |
| T-10 | T7 | Stage display (pre-drive/road/post-drive grouping + blocked reasons) | Templates initiative |
| T-11 | T8 | Full-matrix QA (offline, migration, RTL, tenant switch) | T-01..T-10 |

JC-01..JC-06 (M1) and JC-07/JC-08 remain as previously carded; T-track avoids
re-carding switcher (M1-06), offline schema (M1-11/JC-05), report sharing (R2-02).

## 10. Open decisions

- Q131 Signature policy: required always (today's flow) vs per-template/org config. Default: keep required, config later.
- Q132 Stage enforcement depth (ordered-only vs mandatory gates) — with Templates initiative (Q128 twin).
- Q133 Overall-score aggregation: none in v1 (Q129 stands) — confirm no change.
- Q134 Drift schema modernisation vs extend ad-hoc SQL in M1-11 (decide by file-size evidence in card).

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.

## Append 2026-12-16 (founder decision): automatic identifier generation

Applies to this initiative's entities: technical code/id/slug/version inputs are removed from forms
and generated server-side (see 00-decisions.md inventory). Rename/translation never regenerates ids;
existing codes preserved; clone/duplicate mints new ids for new entities only.
