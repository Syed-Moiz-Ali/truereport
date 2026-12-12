# Demo-readiness QA plan — 2026-12 (Monday demo)

Role: test only, no product-code changes. Evidence per case in `evidence/`.
Viewports: desktop 1440x900 + phone 390x844 (technician: 390 primary, 1024 secondary).
Accounts (password `Truereport#Local123`): platform@ (platform), admin.a@ (Workshop A),
tech.a@ (technician A), admin.b@ (Workshop B isolation).

## Phase 0 — Baseline
- 0.1 Automated suites per app (record counts)
- 0.2 `npm run gate` expect 0 findings
- 0.3 API health + one login per account (4)
- 0.4 PROGRESS.md header (versions/URLs/date)

## Phase 1 — Platform admin (8143)
- P-AUTH-01 P0 Wrong password -> inline error, no session, form intact
- P-AUTH-02 P0 Correct login -> /dashboard
- P-AUTH-03 P1 Sign out -> /signin; back button does not restore session
- P-DASH-01 P0 Dashboard loads; numbers traceable to seeded data; nothing invented
- P-DASH-02 P1 Dashboard loading skeleton on hard refresh (error/empty if reachable)
- P-WKS-01 P0 Workshops list: search, status pill, counts; A and B visible
- P-WKS-02 P0 Workshop record: staff rows, jobs, status actions; data matches
- P-WKS-03 P1 New workshop: validation; create throwaway W-QA then retire it
- P-CHK-01 P0 Checklist items: list/search/filter/counts; 30-point checklist visible
- P-CHK-02 P0 Item edit Basics: fields load; derived standard shown as fact; save persists
- P-CHK-03 P0 Item edit Content: sections+items; add item from library; save; reopen
- P-CHK-04 P0 Item edit Evidence: add rule, min photos/videos; validation blocks publish
- P-CHK-05 P1 Item edit Fields: issue field add, served catalogs, dependencies
- P-CHK-06 P1 Item edit Bands: add band, derived standard updates, remove band
- P-CHK-07 P0 Item edit Review: translation gate "Needs translation"; publish blocked/allowed; published read-only
- P-CHK-08 P1 New item flow: create -> appears in list; category assignment
- P-CAT-01 P1 Categories: rename/reorder; empty state
- P-OPT-01 P1 Option sets: backend-defined locked; custom set add value; translations link
- P-TPL-01 P0 Templates index: counts, search, status chips, grid/list toggle
- P-TPL-02 P0 Template builder: version strip, details save, categories/items toggle + reorder
- P-TPL-03 P0 Publish template with confirm + translation gate; published read-only
- P-TPL-04 P1 Create draft from published; approve/reject only when served
- P-HLT-01 P1 Config health: banner, severity groups, references, Fix routes per entity
- P-DOC-01 P1 Document types: add (auto code), edit keeps code, reorder, retire/activate
- P-LNG-01 P1 Languages: cards, readiness %, coverage sheet, add language from catalog
- P-TRN-01 P1 Translation desk deep link ?lang=ar&scope=ui
- P-TRN-02 P1 Approve a pending string; coverage moves; nothing invented appears
- P-TRN-03 P2 Generate translations (LibreTranslate) -> job strip, counters move
- P-AUD-01 P0 Audit log: served filter options; date from/to
- P-AUD-02 P0 Event dialog: entity, actor, reason, metadata; no raw enum codes
- P-AUD-03 P1 Export CSV/JSON downloads; empty result does not call API
- P-PRF-01 P1 Profile: identity, language switch, admin rows, sign out
- P-RED-01 P2 /configuration/transitions redirects to /profile (screen removed)

## Phase 2 — Workshop admin (8144)
- W-AUTH-01 P0 Login admin.a -> /workshop/overview; technician credentials rejected
- W-OVR-01 P0 Overview counts match the 3 seeded jobs and statuses
- W-JOB-01 P0 Jobs list: rows, status filters, search; Workshop A only
- W-JOB-02 P0 Job record: vehicle, customer, progress, assigned technician
- W-JOB-03 P0 Create job from published template: validation, picker, appears in list
- W-JOB-04 P1 Edit job details; save persists after reload
- W-JOB-05 P1 Review: actions only when served; reason required where enforced
- W-JOB-06 P1 Publish: confirm + resulting status; published job read-only where expected
- W-JOB-07 P0 Report PDF: generates, downloads, opens, contains vehicle + results
- W-STF-01 P1 Staff list; add technician (temporary password); record role
- W-STF-02 P1 Disable/reactivate staff with required reason; pill updates
- W-TPL-01 P1 Templates list; open a version; published read-only
- W-SET-01 P2 Settings: language/workshop preferences persist
- W-NTF-01 P2 Notifications: list, unread badge, mark read
- W-ISO-01 P0 Isolation: admin.b sees Workshop B only, zero Workshop A data

## Phase 3 — Technician (8145, phone-first 390; secondary 1024)
- T-AUTH-01 P0 Login tech.a -> /jobs; workshop-admin credentials rejected
- T-BAY-01 P0 Bay KPIs equal rendered jobs (JOBS = DONE + LEFT), plural-safe
- T-BAY-02 P0 Now card: live job, progress x/y, primary action in thumb zone
- T-BAY-03 P1 Next/Later rows: time, vehicle, plate, chip; tap opens job
- T-BAY-04 P1 Done today expands with served counts; filter sheet served values
- T-BAY-05 P1 Offline line + shell sync strip reflect real state; zero when clean
- T-JOB-01 P0 Job board: sections x/y, result dots, header progress x/30
- T-JOB-02 P0 "Open next" targets first incomplete; all-complete -> summary
- T-JOB-03 P1 Section tap filters; Summary action pushes /summary
- T-JOB-04 P1 Photo gate banner only when no vehicle photo; capture works
- T-ITEM-01 P0 Item sheet: result required, Save disabled "Choose a result first"
- T-ITEM-02 P0 Defect found -> issue fields appear; required fields block save
- T-ITEM-03 P0 Measurement reading -> band chip evaluates; no auto-select
- T-ITEM-04 P0 Evidence: required hint, capture photo, queued chip, 44px delete
- T-ITEM-05 P1 Notes: required/optional per rule; char counter; not-allowed -> no field
- T-ITEM-06 P1 Save & next / last item -> Save -> board
- T-ITEM-07 P1 Read-only job (view verb): values, no footer primary
- T-EVD-01 P0 Capture sheet: photo/gallery, type picker when served, compression, errors
- T-EVD-02 P1 Viewer: zoom, metadata, annotate/delete/close; no clipping 390/200%
- T-EVD-03 P1 Markup: pen/arrow/rectangle, undo, clear; save returns annotated photo
- T-SUM-01 P0 Summary: server score+grade, results, issues, evidence count, sign-off gating
- T-SIG-01 P0 Signature: empty disables; draw/undo/clear; submit -> confirmation
- T-CMP-01 P0 Completed: served status only, grade, Back to bay
- T-SYN-01 P1 Sync screen counts real; empty = all synced
- T-SYN-02 P1 Offline queue: 2 answers offline -> strip 2 -> online -> clears, no dupes
- T-CNF-01 P2 Conflict detail: server vs mine diff; implemented actions resolve; no internal IDs
- T-PRF-01 P1 Profile: language EN<->AR RTL flips, sync row, inbox badge, sign out
- T-INB-01 P1 Inbox: rows, unread dot, mark-all (confirm >3), pagination, empty state
- T-ERR-01 P1 Unknown route 404 with way home; unauthorized role -> /unauthorized

## Phase 4 — Cross-app E2E (sequential, one session, ~15 min)
- E2E-01..E2E-16: platform counts -> published template -> derived standard ->
  workshop Land Cruiser progress -> create QA job (QA Demo / QA-9001, Tech A) ->
  technician bay sees it -> answer 3 items -> offline answer + queue -> online clears ->
  photo with markup on defect item -> summary/sign/signature/completed ->
  workshop progress + review -> PDF report -> platform audit trail -> translation
  approve (ar/ui) -> config health verdict -> Workshop B isolation check.
  Screenshot after every step.

## Phase 5 — Negative / environment
- N-01 P0 Backend stopped -> clear error + retry per app, no blank/spinner-forever
- N-02 P1 Backend restarted -> retry works without re-login
- N-03 P1 Hard refresh deep route loads directly (no 404 cascade)
- N-04 P1 200% zoom each app: no clipping/overlap
- N-05 P1 Arabic RTL each app; plates/ids stay LTR
- N-06 P2 Invalid/expired token (cleared storage) -> sign-in redirect, no crash

## Phase 6 — Demo rehearsal
- R-01 DEMO-SCRIPT.md: E2E path, timings, URLs, accounts per switch; target 12 min
- R-02 Perform it once timed; record hesitations/surprises
- R-03 List screens NOT to show live (S1/S2 defects, known gaps)
- R-04 Readiness verdict

## Known non-defects (do not report)
- No served vehicle photos (branded placeholder by design)
- /configuration/transitions redirects to /profile (deliberately removed)
- Some ES/FR/AR secondary strings fall back to English (frozen parity debt)
- No dark mode; markup viewport letterbox intentional
- Slow first Flutter web load (JIT) unless >30s or blank
