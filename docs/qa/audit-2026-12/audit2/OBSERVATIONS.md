# OBSERVATIONS — per-surface review (Wave F)

Format per brief. Evidence paths: `evidence/audit2/C_*.png` (AUDIT.2), `../evidence/Q3/*.png` (AUDIT.1), `../evidence/Q2/cases.jsonl`, FULLFLOW evidence referenced as `FF:`.

## Platform screens

### OBS-01 platform — sign-in
Tested: A2 auth cases (B-AUTH-01), FULLFLOW logins. Result: PASS
Observation: Role-aware redirect works; errors are inline and specific. The sign-in page itself offers no language control — language lives post-login (profile), so a first-time Arabic user must sign in in English first.
Suggestion: Add language picker to sign-in (top-right, like technician app already has).
Product view: Enterprise IdP-style entry: language + region selectable before credentials, SSO hints for admins.
Impact: First-run friction for non-English workshop admins. Priority: P2 Effort: S Linked: IMP-24

### OBS-02 platform — dashboard
Tested: Q3 dashboard 1440/390 loaded+loading captures. Result: PARTIAL
Observation: Numbers mostly reconcile, but Flow card still contradicts Jobs-by-status (Created `0 +37`, D-A2 family re-verified); 390px range control clips “30D”; cold load skeleton ≥6s with no progress text.
Suggestion: One range predicate for all cards (IMP-18); segmented control scrolls horizontally on small screens.
Product view: Exec dashboard where every KPI shows denominator + range and hover highlights backing rows.
Impact: Executives distrust counters. Priority: P1 Effort: M Linked: IMP-18, D-A2

### OBS-03 platform — workshops list
Tested: Q3 list 1440/390, keyboard focus. Result: PASS
Observation: Counts (5 workshops · 3 active post-cleanup) match hierarchy API; focus ring visible. Status filter chips include odd non-status entries (Depot hub, Draft/Published mix workshop/job vocabularies).
Suggestion: Split filters into Status (Active/Inactive/Disabled/Retired) only; move depot/draft concepts out.
Product view: Clean faceted filter bar like Linear views.
Impact: Minor confusion. Priority: P2 Effort: S Linked: IMP-08

### OBS-04 platform — workshop record
Tested: FF record screenshot + B-WS cases. Result: PARTIAL
Observation: Overview/Staff/Activity tabs are good, but Jobs/Templates/Health for the workshop are absent; raw UUID shown nowhere here (good) yet activity uses truncated IDs.
Suggestion: IMP-02 (360° record with Jobs/Templates/Health tabs + human labels).
Product view: CRM account page with KPI strip and deep-linking counts.
Impact: Admins context-switch to audit journeys. Priority: P1 Effort: M Linked: IMP-02

### OBS-05 platform — workshop form
Tested: FF ui_new_workshop_form. Result: PASS
Observation: Form is honest (contact email labelled as first-admin sign-in). No inline validation sampled on blur; timezone/location fields present in API but absent in UI form (API-only fields surprise integrators).
Suggestion: Blur validation + “timezone” picker (currently API-only) or drop from API contract.
Product view: Wizard with inline checks and a review step mirroring the record page.
Impact: Low. Priority: P2 Effort: S Linked: IMP-20 (pattern)

### OBS-06 platform — checklist items list
Tested: Q3 items 1440/390. Result: PARTIAL
Observation: Three duplicate “In review” chips; 390px tabs clip; header published count shifted 32→31 after retire without explanation (correct but opaque).
Suggestion: IMP-08 (dedupe chips, honest counts, saved views).
Product view: Linear-style views with reconciling counts.
Impact: Daily-use friction for the most-used master-data screen. Priority: P1 Effort: S Linked: IMP-08, A-FF-08/09

### OBS-07 platform — item editor (6 steps)
Tested: FF edit screenshot + B-ITM-02..06 (fields/bands/rules/publish). Result: PARTIAL
Observation: Steps persist correctly (DB-verified). Basics shows derived spec instead of authored text (A-FF-13); sensor/tool free-text shows “Legacy tool” warning — free-text remnants in a picker-driven UI.
Suggestion: IMP-05 (label derived vs authored); constrain sensor/tool to picker values.
Product view: Steps with per-step readiness dots (like Shopify product form) — publish readiness visible from step 1.
Impact: Authors misread what technicians see. Priority: P1 Effort: M Linked: IMP-05, IMP-03

### OBS-08 platform — categories
Tested: B-CAT-01..04 + FF. Result: PARTIAL
Observation: Create/rename/reorder work; rename requires updating translations.en (invisible rule — first attempt silently no-ops 200); retire impossible after items retire (D-FF-10).
Suggestion: IMP-06 guided move-out retire; rename field edits the en translation directly (no hidden payload rule).
Product view: Taxonomy manager with drag reorder + guided retire sheet.
Impact: Category cleanup blocked; rename confusion. Priority: P1 Effort: M Linked: IMP-06

### OBS-09 platform — option sets
Tested: B-OPT-01..04, AUDIT.1 Q3 page. Result: PARTIAL
Observation: Create-set affordance dead-ends at 422 backend-defined; locked vs editable sets indistinguishable at a glance.
Suggestion: IMP-07 (lock badges, remove create, live technician-sheet preview).
Product view: System sets read-only with lock chips; editable sets show phone preview.
Impact: Admins waste time on impossible actions. Priority: P1 Effort: S Linked: IMP-07

### OBS-10 platform — templates index
Tested: B-TPL-01..07, FF. Result: PARTIAL
Observation: Pending-approval state is visible but the page offers no path forward for a single admin (approve button would 409); counts/version strip good.
Suggestion: IMP-09 approvals inbox + submitter timeline; disable self-approve with explanation tooltip (“Another platform admin must approve”).
Product view: Approval inbox with ageing badges (GitHub PR style).
Impact: Core publishing flow appears broken. Priority: P0 Effort: L Linked: IMP-09, D-FF-02

### OBS-11 platform — template builder
Tested: B-TPL-02/03, FF. Result: PASS
Observation: Categories/items assignment persists (DB itemCount=1); platform vs workshop payload shapes differ silently (wrong-shape PUT = silent no-op in AUDIT.1 — API robustness).
Suggestion: Server rejects unknown item fields with 422 listing expected shape; builder shows impact preview (IMP-10).
Product view: Builder with right-rail diff/impact summary before publish (IMP-10).
Impact: Silent no-ops waste debugging time. Priority: P1 Effort: S Linked: IMP-10

### OBS-12 platform — document types
Tested: C doc dialog (created A2_UI_DOC DRAFT via UI), B-DOC-01..05. Result: PARTIAL
Observation: UI dialog has no code input (Field code “—”) yet save succeeds by client-side slug generation, landing DRAFT with no activation guidance; direct API without code 422s (A2-NEW-02). Header counts (“7 Required · 5 Activate”) don’t obviously reconcile (7 types listed vs 9 total incl retired).
Suggestion: Show generated code live in dialog; after save, toast “Draft — activate to include in new reports” with Activate action; server accepts omitted code (slugify).
Product view: IMP-12 slug preview + impact-aware Required toggle.
Impact: New doc types silently unused until activated. Priority: P1 Effort: S Linked: IMP-12

### OBS-13 platform — config health
Tested: C health page (1 Error translations 334, 5 Healthy). Result: PARTIAL
Observation: Page is readable and grouped, but “Review health” buttons all look identical regardless of fix destination; no dangling-reference checks (E20 retirements invisible); backlog dropped 11,402→334 after mass approvals with no trend explanation.
Suggestion: IMP-17 guided fix-it tasks + dangling-ref checks + trend.
Product view: Repair console with per-issue Fix buttons landing on pre-filtered lists.
Impact: Ops must interpret, not act. Priority: P0 Effort: M Linked: IMP-17

### OBS-14 platform — languages
Tested: C languages page, B-LANG-01. Result: PARTIAL
Observation: Rich cards (readiness %, blockers) but Content 0/2124 contradicts desk REVIEWED reality (A2-NEW-06); DE card presumably shows healthy % despite English-identical bundle (A2-NEW-03).
Suggestion: Label the two content denominators; gate LIVE on translated ratio (IMP-43).
Product view: Launch-checklist cards with task rows (IMP-15).
Impact: Wrong go-live decisions. Priority: P0 Effort: S Linked: IMP-13/15, A2-NEW-03/06

### OBS-15 platform — translation desk
Tested: FF deep-link capture, B-TR-01..05, AUDIT.1 bulk real. Result: PARTIAL
Observation: Desk is powerful (Generate 50, Approve eligible, keyboard hints A/R/E/J/K) but bulk scope defaults are dangerous (A-FF-03) and safety-critical handling is explained only in fine print (“80 eligible · 3 safety-critical need individual review”).
Suggestion: IMP-14 scoped job composer with preview.
Product view: Lokalise-style job composer: scope chips → preview diff → run with progress.
Impact: Mass-approval accidents. Priority: P0 Effort: M Linked: IMP-14

### OBS-16 platform — audit log
Tested: FF audit screenshot, B/E18 sweep. Result: PARTIAL
Observation: Trail is complete and humanized; entity shows truncated UUIDs; reference search misses events (D-FF-08); actor filter is by role in UI (good) but API needs userId.
Suggestion: IMP-16 labels + saved searches + export presets.
Product view: Compliance console with entity labels and expandable diffs.
Impact: Investigators export-and-grep instead of searching. Priority: P1 Effort: M Linked: IMP-16

### OBS-17 platform — profile
Tested: Q3 profile capture, B auth cases. Result: PASS
Observation: Clean account card, language + direction shown, password change entry. No sessions/TOTP visibility despite backend 2FA support.
Suggestion: IMP-19 sessions + TOTP status cards.
Product view: GitHub-style security settings.
Impact: Admins can’t see/revoke their own sessions. Priority: P2 Effort: S Linked: IMP-19

## Workshop screens

### OBS-18 workshop — sign-in
Tested: AUDIT.1/Q3 logins. Result: PASS
Observation: Branded, clear error path. Same pre-login language gap as platform.
Suggestion: Language picker on sign-in (shared component).
Product view: Consistent entry across apps.
Impact: Low. Priority: P2 Effort: S Linked: IMP-24

### OBS-19 workshop — overview
Tested: not captured as its own route this wave (jobs list is the landing). Result: PARTIAL
Observation: Overview exists in nav but AUDIT.2 did not capture it; dashboard API exists (timed 23ms). Recorded as coverage gap, not a product defect.
Suggestion: Capture in next UI wave; consider merging Overview KPIs into Jobs header to avoid duplicate landing surfaces.
Product view: One home surface per role.
Impact: Unknown. Priority: P2 Effort: S Linked: C1 follow-up

### OBS-20 workshop — jobs list
Tested: Q3 jobs 1440/390. Result: PARTIAL
Observation: Clean list; 390px status chips clip; search present. Counts chips (Assigned/In progress/Approved/Published) reconcile with DB statuses sampled.
Suggestion: Scrollable chip row; “Needs review” ageing badge when submissions wait >24h.
Product view: Operations queue with ageing (like support inboxes).
Impact: Mobile admins can’t see all filters. Priority: P1 Effort: S Linked: IMP-21

### OBS-21 workshop — job form (create)
Tested: B-JOBA/B-JOBB creates (API), FF UI form from demo QA. Result: PARTIAL
Observation: Required-field honesty (VIN/odometer/transmission/fuel) only surfaces at submit 422 (D-B3 family re-verified). Template picker correctly offers workshop+platform sources.
Suggestion: IMP-20 inline validation + honest required marks.
Product view: Validated form with live VIN check and disabled-until-valid submit.
Impact: Every manual job creation risks a failed first submit. Priority: P1 Effort: M Linked: IMP-20

### OBS-22 workshop — job record
Tested: C jobA record + overflow menu. Result: PASS
Observation: Review status, findings, submissions, activity timeline all present and correct post-completion; overflow menu is state-scoped (Public-link consent / Close job only for Approved — appropriate). Pre-submission counts still lag (D-FF-07, B-TEC-06B itemsAssessed=0 with notes present).
Suggestion: IMP-21 single timeline; fix count derivation at source.
Product view: One activity timeline (status + submissions + links).
Impact: Mid-inspection progress misread. Priority: P1 Effort: M Linked: IMP-21, D-FF-07

### OBS-23 workshop — review
Tested: B-TEC-06B snapshot + FF submitted review. Result: PARTIAL
Observation: Post-submission review is excellent (result/score/evidencePhotos+videos/signature). Pre-submission: resultCode null, counts 0 despite saved assessment + notes visible — internally inconsistent rows.
Suggestion: Derive counts from assessments table directly (same query as findings); show “Saved by technician · not yet submitted” state explicitly.
Product view: Live progress that cannot disagree with findings.
Impact: Admins may chase technicians for work already saved. Priority: P1 Effort: S Linked: IMP-21

### OBS-24 workshop — publish
Tested: C publish screen capture via misclick + B-JOBA-PUBLISH4. Result: PASS
Observation: Publish checklist is exemplary (per-check rows, PDF toggle, per-document Copy link). Oddity: every document row shows identical “325 KB · 1 min ago” — identical sizes suggest one generated PDF reused per type; worth verifying contents differ per document type.
Suggestion: Show report version + generated-at per document; label copy-link per document purpose.
Product view: Release checklist (Vercel deploy page pattern) — already close; keep.
Impact: Low (verify doc contents). Priority: P2 Effort: S Linked: OBS-24 verify

### OBS-25 workshop — report
Tested: B-JOBA-PDF4 (200, >10 KB), retry PASS. Result: PASS
Observation: PDF generation/retry solid. Toggle off/on persists in DB (pdf_download_enabled 0→1 asserted).
Suggestion: Show generation attempts/last-generated in report card (data exists in DTO).
Product view: Report card with version, size, attempts, download — mostly there.
Impact: Low. Priority: P2 Effort: S Linked: IMP-37

### OBS-26 workshop — staff list
Tested: Q3 staff page. Result: PASS
Observation: Counts reconcile (5 members · 3 active; disabled E2E/AUDIT rows badged correctly). Search + role chips present.
Suggestion: Add “Disabled” filter chip for audits.
Product view: People directory with status filters.
Impact: Low. Priority: P2 Effort: S Linked: IMP-22

### OBS-27 workshop — staff member (form/drawer)
Tested: C staff member page. Result: PARTIAL
Observation: Access card shows raw UUID ID (unhelpful), Credentials reset inline with strength meter (good), Lifecycle Deactivate single button in soft-red card; **no Transfer action in workshop UI** (platform-API only, verified A→B→A in B-ST-08/09).
Suggestion: IMP-22 member drawer with Transfer (platform-initiated note), hide raw UUID behind “Copy ID”.
Product view: Slack-style member drawer.
Impact: Transfers require platform-admin API knowledge. Priority: P1 Effort: S Linked: IMP-22

### OBS-28 workshop — templates list
Tested: C templates + Duplicate click → builder. Result: PASS
Observation: Source/status counts reconcile; Duplicate clones instantly into editable draft builder (Copy) 3 — name clutter shows years of test copies have no cleanup affordance in UI.
Suggestion: Duplicate asks for name (prefilled “Copy of X”) + retire from row overflow.
Product view: Template library with clone naming + lifecycle actions.
Impact: Copy proliferation. Priority: P2 Effort: S Linked: IMP-11

### OBS-29 workshop — template builder
Tested: C builder capture (30 selected, categories with counts, reorder arrows). Result: PASS
Observation: Dense but coherent; category rows truncate names (“Suspension, Steering & …”) with counts doing the talking.
Suggestion: Tooltip/full-name on hover; dirty-state guard on back navigation (unsaved draft loss risk untested).
Product view: Builder with persistent selected rail (already good) + unsaved-changes guard.
Impact: Accidental loss risk. Priority: P2 Effort: S Linked: IMP-11

### OBS-30 workshop — settings
Tested: AUDIT.1 settings capture (coverage gap closed visually). Result: PASS
Observation: Language list + password strength meter clear. Scope/persistence not explained (IMP-24).
Suggestion: Scope captions + saved ticks.
Product view: Settings cards with “applies to” captions.
Impact: Low. Priority: P2 Effort: S Linked: IMP-24

### OBS-31 workshop — notifications
Tested: B bell → list (AUDIT.1), mark-read API. Result: PARTIAL
Observation: Workshop side has per-id read only; no mark-all (technician side has it — inconsistency across apps).
Suggestion: IMP-23 parity: mark-all + type filters + deep links on both apps.
Product view: Same inbox pattern everywhere.
Impact: Admin inbox triage. Priority: P1 Effort: S Linked: IMP-23

## Technician screens (390 primary)

### OBS-32 technician — sign-in
Tested: Q3 sign-in EN + FULLFLOW AR. Result: PARTIAL
Observation: Clean, glove-friendly; Arabic toggle on sign-in did not flip chrome in FULLFLOW attempt (still open minor); language preference persists server-side after login (account-level, good).
Suggestion: Fix sign-in toggle to apply immediately (preview mode) or remove until post-login.
Product view: Immediate localized entry like mobile banking apps.
Impact: First-run AR users sign in English once. Priority: P2 Effort: S Linked: IMP-01 pattern

### OBS-33 technician — bay
Tested: Q3 bay EN/AR 390+1024, filter sheet. Result: PASS
Observation: KPIs reconcile with rows; Done-today expansion works; filter sheet (search/when/status/Apply) is complete; “30 من 1” progress bidi awkwardness in AR.
Suggestion: Fix progress-string bidi (“1 من 30”); add filter-active indicator chip on bay when filters applied (sheet closes silently otherwise).
Product view: Task list with visible filter state.
Impact: Low-medium. Priority: P2 Effort: S Linked: IMP-30

### OBS-34 technician — job board
Tested: FF/Q3 board (read-only completed), AUDIT.1 in-progress flows. Result: PARTIAL
Observation: Sections + progress dots excellent; completed-item tap no-op (D-FF-13); “No vehicle photo yet” banner shows even on published jobs (noise after completion).
Suggestion: IMP-31 read-only sheet parity; hide vehicle-photo nudge once submitted.
Product view: One board model for open/completed.
Impact: Technicians can’t re-check completed answers in place. Priority: P1 Effort: S Linked: IMP-31

### OBS-35 technician — item sheet
Tested: AUDIT.1 API flows (band mismatch, evidence rules, notes rules), Q3 read paths. Result: PARTIAL
Observation: Server validation is strong (band/evidence/required-field errors are field-specific), but requirements surface only on failed save; no live band gauge (IMP-27) or requirement checklist (IMP-26).
Suggestion: IMP-26/27 in-sheet guidance.
Product view: Checklist-style sheet that teaches requirements before capture.
Impact: Field rework on first save attempts. Priority: P0 Effort: M Linked: IMP-26/27

### OBS-36 technician — evidence capture/strip/queue
Tested: B-TEC-02B/04B (init rules, upload, delete DB-asserted), sync screen. Result: PARTIAL
Observation: Capture validation is strict and coded (mime/source/window/resolution/duration all enforced with field errors — genuinely good). Queue visibility post-save is thin; compress step invisible server-side.
Suggestion: Show per-evidence status chips (Pending/Verified/Failed) in strip (data exists: qualityStatus).
Product view: Upload queue with per-file states (like banking app attachments).
Impact: Technicians can’t tell verified vs pending at a glance. Priority: P1 Effort: S Linked: IMP-25/26

### OBS-37 technician — viewer/markup
Tested: NOT RUN this wave (canvas coords); AUDIT.1 API captioned-photo path + demo-QA markup history. Result: PARTIAL (blocked)
Observation: Markup draw/save/reopen remains unverified in AUDIT.2; API evidence path fully verified.
Suggestion: IMP-28 full-screen editor; add UI test with golden interaction (widget test exists? capture in next wave).
Product view: Photo editor with tools + original/marked pair.
Impact: Evidence quality feature unproven. Priority: P1 Effort: M Linked: IMP-28

### OBS-38 technician — summary
Tested: Q3 summary 75/C expanded + B summaries. Result: PASS
Observation: Grade, results by category, issues, evidence count, Published state, disabled Sign off — all coherent. Results rows expand to item results.
Suggestion: Show score composition (per-category scores) — data exists server-side.
Product view: Report card with drilled-down scoring.
Impact: Low. Priority: P2 Effort: S Linked: IMP-21 pattern

### OBS-39 technician — signature
Tested: API signature PASS (B-TEC-11B DB row); UI pad NOT RUN (needs in-progress fully-assessed job in UI). Result: PARTIAL (blocked)
Observation: Server accepts drawn PNG with hash; empty rejected 422. Undo/clear UI unverified.
Suggestion: IMP-29 + widget/golden interaction test.
Product view: Large canvas, Undo/Clear, typed fallback.
Impact: Signing is legally sensitive — must be UI-proven. Priority: P1 Effort: S Linked: IMP-29

### OBS-40 technician — completed
Tested: FF/Q3 completed states (PENDING_REVIEW→APPROVED→PUBLISHED). Result: PASS
Observation: Served status + recap + Open board all coherent; “Back to bay” pattern present via board navigation.
Suggestion: None critical; keep.
Product view: Confirmation + recap (already enterprise-clean).
Impact: —. Priority: P2 Effort: S Linked: —

### OBS-41 technician — sync
Tested: sync empty 200, conflict lifecycle B-CONF-01…07 (list/detail/resolve USE_SERVER → blockers cleared), Arabic sync screen 0/0/0. Result: PARTIAL
Observation: Conflict machinery works after first update (resolve resolved both open conflicts at once); create-vs-create window remains (A2-NEW-01); offline drain still broken (D-C2, not re-run).
Suggestion: IMP-25 outbox + per-field diff UI (conflict_diff.dart exists — wire to real conflicts).
Product view: Mission-control sync screen with per-item retry.
Impact: Field data-loss trust. Priority: P0 Effort: L Linked: IMP-25, A2-NEW-01

### OBS-42 technician — conflict
Tested: B-CONF-01…11 (detail, resolve USE_SERVER, summary blockers, complete). Result: PASS (mechanism) / FAIL (window)
Observation: Detail response lacks client payload fields (only ids/revisions/state) — the diff UI cannot show “mine vs theirs” from this DTO alone (serverPayloadJson exists in conflict list rows from sync response but detail endpoint returns slim object).
Suggestion: Include both payloads (client + server) in conflict detail DTO.
Product view: Side-by-side diff cards.
Impact: Resolution is blind — user picks without seeing diff. Priority: P0 Effort: M Linked: IMP-25

### OBS-43 technician — profile
Tested: Q3/FF profile (EN/FR/AR). Result: PASS
Observation: Language/Sync/Notifications/Sign-out clean; sync row doubles as status summary.
Suggestion: Show account language source (account vs device) — ties to OBS-30.
Product view: Account card with preferences.
Impact: Low. Priority: P2 Effort: S Linked: IMP-24

### OBS-44 technician — language sheet
Tested: FF picker (en/es/fr/de/ar/fa) + switches EN→FR→AR. Result: PARTIAL
Observation: Picker lists LIVE languages incl. fa (LR bug D-FF-06) and de (99.8% English A2-NEW-03) with direction chips — chips faithfully show bad data. FR switch leaves mixed English strings.
Suggestion: Gate picker by readiness (IMP-43); fix FR leftovers (Done today / unread strings).
Product view: Honest language list — only offer what’s translated.
Impact: Non-English technicians get English product labelled otherwise. Priority: P0 Effort: M Linked: IMP-43, A2-NEW-03

### OBS-45 technician — inbox
Tested: C inbox + mark-all executed (dots cleared; API unread=0 verified). Result: PASS
Observation: Mark-all has confirm sheet (good destructive pattern); rows are human sentences with job refs; timestamps Arabic-formatted.
Suggestion: Type filters (Assigned/Cancelled/System) like workshop IMP-23.
Product view: Triageable inbox.
Impact: Low. Priority: P2 Effort: S Linked: IMP-23

### OBS-46 global — shell/nav, error states, 404
Tested: Q3 routes + abort + bogus route. Result: PARTIAL
Observation: Shells consistent; 404 page clean (Back button); API-down = skeleton forever on platform lists (GAP-U3); unauthorized deep links redirect to sign-in (secure default).
Suggestion: Global error-state pattern: skeleton → (timeout) → error card with Retry + traceId (IMP-17/21 pattern).
Product view: Every list fails loudly and recoverably.
Impact: Users can’t distinguish slow vs down. Priority: P0 Effort: M Linked: GAP-U3

## API group observations (one good + one change each)

### OBS-47 api — auth
Good: refresh rotation + reuse rejection + session invalidation on disable/logout all verified. Change: logout-all with `{}` succeeds (by design) but driver sessions must handle it — document session-kill semantics in spec examples. Linked: IMP-32. P2/S.

### OBS-48 api — workshops/staff (hierarchy)
Good: counts/member data reconcile UI↔API↔DB. Change: raw UUIDs in member Access card (UI) and audit entities — label resolution server-side (IMP-16). P1/M.

### OBS-49 api — items/categories/option-sets (master)
Good: versioned sub-resources (fields/bands/rules) persist and gate properly; band direction enum validated. Change: silent no-op on wrong-shape template-item PUT + category rename payload rule invisible (OBS-08/11). P1/S.

### OBS-50 api — templates (platform)
Good: maker-checker + reject/re-request state machine is sound (DB status transitions verified). Change: approval unreachable single-admin (D-FF-02) — the state machine needs a second actor path (IMP-09). P0/L.

### OBS-51 api — templates (workshop)
Good: publish/clone/draft lifecycle DB-verified. Change: retire leaves currentPublishedVersionId pointing at retired version (E20) — clear or repoint on retire. P1/S.

### OBS-52 api — documents/languages
Good: reorder + edit-keeps-code verified. Change: auto-code absent in API (A2-NEW-02), DE go-live gate absent (A2-NEW-03). P0/S.

### OBS-53 api — translations/content desk
Good: authored-write → REVIEWED semantics + gate loop works (fully automated in AUDIT.2). Change: backfill defaults maximal (A-FF-03) + per-item generate missing (GAP-A3). P0/M (IMP-14).

### OBS-54 api — audit/health/dashboard (governance)
Good: exports (CSV/JSON) + filters work; health backlog number dropped 11,402→334 as jobs processed (system converges). Change: reference search incomplete (D-FF-08); health lacks dangling-ref checks (GAP-A12). P1/M.

### OBS-55 api — jobs (workshop)
Good: optimistic versioning (409 stale), idempotent create, state machine refusals are coded (JOB_NOT_*). Change: snapshot row lazy (A2-NEW-05); acknowledge reason requirement only discovered by trial (422 REASON_REQUIRED is at least explicit). P1/S.

### OBS-56 api — assessments/evidence/signature
Good: field-specific validation (band mismatch, notes-not-allowed, evidence rules) with coded errors; evidence lifecycle DB-verified incl. soft-delete. Change: create-vs-create lost update (A2-NEW-01) + minVideos hardcode (D-FF-03). P0/M.

### OBS-57 api — reports/public links
Good: publish/rotate/revoke lifecycle DB-verified (token_hash storage, status transitions); PDF toggle persists. Change: localhost base URL (D-FF-12) + undocumented surface (GAP-A1). P1/M (IMP-37).

### OBS-58 api — delivery
Good: Idempotency-Key enforced (400 without), recipient allowlist fails closed (403). Change: allowlist invisible to operators (A2-NEW-04); channel availability (SMS/WhatsApp false) not explained in UI. P1/S.

### OBS-59 api — sync/conflicts
Good: conflict records + USE_SERVER resolution + completion gating all work after first update. Change: create-vs-create window (A2-NEW-01) + detail DTO lacks payloads for diff UI (OBS-42). P0/M.

### OBS-60 api — reference/i18n bundles
Good: bundles complete (0 missing keys vs EN) and fast (3ms languages). Change: DE identical-to-EN (A2-NEW-03); bundle fan-out ×5 (A-FF-11). P0/M.
