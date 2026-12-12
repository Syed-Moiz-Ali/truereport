# RESULTS — FULLFLOW.1 CRUD matrices + edges

Method: sequential tester-only run. Producer mutations via API (Python client,
saved JSON per case) + UI screenshots for consumer surfaces. Objects prefixed
`E2E-`, IDs in PROGRESS.md / evidence. Cleanup retire/disable applied at end
(see CLEANUP evidence + leftovers below).

## Edge summary (see EDGES.md)

PASS: E1 E2 E3 E4 E6 E7 E8* E9 E10 E11* E12 E13 E14 E15* E16* E17 E18* E19 E20 E22 (* = pass with recorded defect/caveat)
FAIL: E5 platform-publish leg (maker-checker unreachable, D-FF-02; consumer half PASS via workshop template), E21 conflict semantics (last-write-wins, D-FF-11)

## Phase 1 CRUD matrix

### Platform (8143 / API)
| Module | Create | Read/reopen | Update | State actions | Verdict |
|---|---|---|---|---|---|
| P1.1 Workshops | PASS (201, counts 4->5) | PASS list/search/record/hierarchy | PASS edit | deactivate+reason PASS, reactivate PASS; sign-in while disabled still 200 (D-FF-01) | PASS* |
| P1.2 Checklist items | PASS (UI-shaped payload; missing sampleData=400) | PASS list/filter/reopen fields-bands-rules | PASS via version sub-resources | draft PASS (creation), publish after translation gate PASS, retire PASS (cleanup) | PASS* (D-FF-04/05) |
| P1.3 Categories | PASS 201 | PASS list | PASS rename (en in translations must change), reorder PASS | retire 409 CATEGORY_IN_USE (even after item retire, D-FF-10) | PASS* |
| P1.4 Option sets | FAIL by design: create always 422 OPTION_SET_BACKEND_DEFINED | PASS list/get values | PASS add/edit/reorder values on unlocked sets (ISSUE_TYPE etc.) | locked sets: retire/code-change 422 asserted; E2E values retired in cleanup PASS | BLOCKED-BY-DESIGN + PASS adaptation |
| P1.5 Templates | PASS create/categories/items | PASS detail/version | PASS draft save | publish-request PASS -> PENDING_APPROVAL; approve FAIL unreachable (D-FF-02); reject PASS; re-request PASS; retire PASS | FAIL (approve) |
| P1.6 Document types | PASS with explicit code; FAIL auto-code (422 CODE_REQUIRED, D-FF-09) | PASS list | PASS edit keeps code, reorder | retire PASS; existing job docs still list it | PASS* |
| P1.7 Languages | PASS add (full payload correct; code-only wrong direction D-FF-06) | PASS cards/readiness/apps/backlog | n/a | retire PASS (fa/he), back to 5 LIVE | PASS* |
| P1.8 Translation desk | n/a | PASS units/review/summary/coverage/failed-jobs per lang + state/entity filters; deep link ?lang=ar&scope=content UI PASS | PASS authored write+edit | approve PASS, reject PASS (->STALE), bulk dry-run PASS (real bulk not run to avoid mass queue mutation), generate: backfill dry-run 205 (bulk-only, per-item generate not run) | PASS* |
| P1.9 Audit | n/a | PASS list + action/entity/search/date filters; actor filter needs userId (email=0) | n/a | export CSV+JSON 200; detail dialog fields present (UI rows) | PASS* |
| P1.10 Config health | n/a | PASS overall (healthy=false, TRANSLATIONS ERROR 11402) + per-entity endpoints (mostly empty OK) | n/a | dangling refs after retires NOT flagged | PASS* |
| P1.11 Profile | n/a | PASS /auth/me | PASS password change (+change back) | logout 204, token then 401; language switch UI PASS on technician (platform header chip observed) | PASS |

### Workshop (8144 / API + UI)
| Module | Create | Read | Update | State actions | Verdict |
|---|---|---|---|---|---|
| P2.1 Jobs | PASS (VIN-valid; fake VIN 422; template picker incl. workshop template) | PASS list/filter/record/review/history | PASS patch plate | assign/reassign PASS; approve PASS; consent/link/publish PASS; unpublish+reason PASS; rotate PASS; revokeLink(reasonCode) PASS; acknowledge pre-approve correctly 409; cancel/reschedule/reject NOT RUN | PASS* |
| P2.2 Staff | PASS add e2e.tech + e2e.btech(B) | PASS list | PASS reset password (new login ok, old 401, reset back) | disable+reason PASS, reactivate PASS; transfer endpoint exists NOT RUN; open member = staff/hierarchy views | PASS* |
| P2.3 Templates | PASS workshop create; platform list shows TPL-30 + E2E-TPL | PASS open version/preview-ish detail | PASS draft v1+v2 save | publish PASS (workshop, no maker-checker); clone NOT RUN (draft-create used); retire PASS | PASS* |
| P2.4 Notifications | n/a | PASS list (12 JOB_* events) | PASS mark-read one (readAt set) | mark-all: no bulk endpoint (per-id only) | PASS* |
| P2.5 Settings | — | NOT RUN (settings page not visited this run) | — | language persistence proven on technician instead | BLOCKED (not tested) |

### Technician (8145, 390px / API + UI)
| Module | Checks | Verdict |
|---|---|---|
| P3.1 Bay | UI PASS: KPIs 2/2/0/0 match rows, Done-today expansion, filters button present (filter behaviour not exercised) | PASS* |
| P3.2 Job board | UI PASS sections/items/read-only banner/View summary; Open-next n/a on completed job | PASS |
| P3.3 Item assessment | API PASS create/update/read-only(summary path; board item tap no-op D-FF-13); validation: band mismatch, evidence rule, NOTES_NOT_ALLOWED (ENG-OIL), required fields; single-point measurement PASS; evidence add/delete PASS; notes optional on E2E item | PASS* |
| P3.4 Evidence | init rules enforced (mime/source/window/resolution/duration); upload+complete VERIFIED; viewer via workshop content 200; annotate: API captioned marked photo (draw-markup UI not re-executed); delete 204 | PASS* |
| P3.5 Summary | UI+API PASS score/grade (100/A job1, 75/C job2), blockers clear/set correctly, evidence list counts | PASS |
| P3.6 Signature | API PASS empty 422, drawn 200 hash; undo/clear UI not exercised | PASS* |
| P3.7 Completed | PASS served states PENDING_REVIEW->APPROVED->PUBLISHED/UNPUBLISHED/REVOKED, recap summary, Open board/Back | PASS |
| P3.8 Sync | API sync empty 200; UI sync screen 0 queued/0 failed/0 conflicts (Arabic captured); retry present; conflict FAIL (E21) | PASS* |
| P3.9 Profile+inbox | UI PASS language EN->FR->AR full RTL flip, notifications 4 unread badge (mark-all not run; per-id read API exists) | PASS* |
| P3.10 Unauthorized/404 | UI 404 page PASS (Arabic); API 401 session-inactive / 403 no-membership / 404 tenant PASS | PASS |

## Phase 3
One-take chain executed twice (job1 v1 1-item, job2 v2 2-item): template/job -> assign -> accept -> evidence -> assess -> sign -> complete -> review -> approve -> publish -> public link/PDF -> audit. API machine time ~1–2s per chain; human-paced script with timings/URLs/accounts in DEMO-PATH.md. Platform-origin leg blocked at template approval (D-FF-02) — workshop-template path used, disclosed in script.

## Cleanup / leftovers
Retired: E2E-TPL (platform), E2E-WorkshopTemplate (workshop v1+v2), E2E-DOC, E2E-ITEM-01, option values E2E-VAL/E2E-VAL-B/E2E-VAL-RETIRE, languages fa/he. Disabled: e2e.tech, e2e.btech, E2E-Workshop. Revoked: job1 link (unpublish), job2 link (revoke CUSTOMER_REQUEST).
Leftovers that cannot be deleted via UI/API: **E2E-CAT** (ACTIVE, retire 409 even after item retired — D-FF-10); jobs JOB-4BE94E43/JOB-44BCB545 remain in APPROVED state (no job delete; links dead); historical assessments/evidence/audit remain by design.
