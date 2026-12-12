# Technician app — T0 audit

Measured 2026-12-11 on branch `chore/project-cleanup`, before any T0 change
except the deletions/guards this wave itself reports. App:
`client/apps/technician_app` (76 lib files at baseline).

## Measured baseline vs the brief

| Metric | Brief | Measured (T0 method) |
| --- | --- | --- |
| lib dart files | 76 | **76** ✓ |
| lib lines | 24,768 | **24,844** by newline-split counting (23,753 by the guard's line count after deleting the dead kit) |
| files > 400 lines | 20 | **20** ✓ (19 after dead-kit deletion) |
| `Color(0x` literals | 42 | **42** ✓ (40 after deletion; 29 in pit_tokens, 9 in pit_dark, 2 signature_screen, 2 in the deleted kit) |
| `Colors.*` usages | 309 | **8, not 309** — the brief's figure could not be reproduced by any counting method over `lib/` (7 are `Colors.transparent`, 1 real in `pit_theme`). The guard freezes the measured 8. |
| Hardcoded `Text('…')` literals | 0 | **1**: brand monogram `'TR'` (pit_brand) |
| test files | 56 | **56** ✓ (incl. harness/support; 16 shots suites) |
| tracked PNGs | 184 | **184** ✓ |
| `DateTime.now()` in tests | 4 tests | **4 call sites in 3 files** (bay_shots shell shots ×1, summary timing ×2, fixtures comment) |
| pit_* files | 9 | **9** + `pit.dart` barrel ✓ |
| `shared/technician_kit.dart` importers | 0 | **0** (lib and test) ✓ deleted in T0 |

Suite baseline (before T0 changes): `flutter analyze` clean; **367 passed,
4 failed** — all four failures are the DateTime-dependent `bay_shell_*`
goldens (0.02–0.11% pixel diffs). Fixed minimally per brief §D by pinning
the shell shots to the existing `_pinnedNow` fixture (shell gained a `now`
passthrough); those 4 goldens regenerated. Everything else untouched.

## Route / screen inventory

From `lib/src/technician_router.dart` (no-touch; read-only audit). Entry:
shell tab = inside `TechnicianShell` IndexedStack; push = GoRoute push;
modal = opaque:false custom transition page or sheet.

| Route | Widget | File | Lines | Entry | Generation (inferred*) |
| --- | --- | --- | --- | --- | --- |
| `/signin` | TechnicianSignInPage | features/auth/signin/technician_sign_in_page.dart | — | root | pit-bay (pit_signin_* widgets) |
| `/jobs` | TechnicianBayPage | features/jobs/bay_home_page.dart | — | shell tab 0 | clean → pit-bay (uses pit kit) |
| `/profile` | TechnicianProfilePage | features/profile/profile_page.dart | — | shell tab 1 | pit-bay |
| `/sync` | TechnicianSyncPage | features/sync/sync_screen.dart | 531 | push (shell middle action / profile) | sync |
| `/inbox` | NotificationInboxPage | features/profile/notification_inbox_page.dart | — | push | profile |
| `/sync/conflicts/:id` | TechnicianConflictPage | features/sync/sync_conflict_page.dart | 435 | push | sync |
| `/jobs/:id` | TechnicianJobBoardPage | features/inspection/job_board_page.dart | 517 | push | queue |
| `/jobs/:id/items/:itemCode` | ItemSheetPage | features/inspection/item_sheet_page.dart (+ item_sheet_view 1,222) | — | modal page | queue |
| `/jobs/:id/summary` | TechnicianSummaryPage | features/review/summary_page.dart (exported via signoff_screen) | 513 | push | review |
| `/jobs/:id/signature` | TechnicianSignaturePage | features/review/signature_screen.dart | — | push | review |
| `/jobs/:id/completed` | TechnicianCompletedPage | features/review/technician_completed_page.dart | — | push | review |
| `/unauthorized` | _TechnicianUnauthorizedPage | technician_router.dart (local) | — | redirect | design_system (AppBar) |
| (errorBuilder) | _TechnicianNotFoundPage | technician_router.dart (local) | — | 404 | design_system (AppBar) |

Unrouted screens/widgets reachable by imperative navigation:
PhotoMarkupPage (feature inspection/photo_markup_page.dart, 1,079; pushed via
MaterialPageRoute from assessment_screen), EvidenceCaptureSheet,
EvidenceViewerSheet (fieldwork), VehiclePhotoGate, AssignmentInvitation,
FindingNote, SignaturePad (widget), BayFilterSheet (pit-bay).
**AssessmentScreen (2,052 lines) is not routed at all** — a queue-generation
duplicate of the job/item flow; replaced, not migrated, in its wave.

\*Generation labels are inferred from naming/imports: *queue* = legacy
inspection flow (job_board/item_sheet/assessment), *clean* = the bay-home
rewrite (features/jobs), *fieldwork* = evidence capture/viewing,
*pit-bay* = anything built on the `pit.dart` barrel. Where a screen mixes
generations the dominant import wins; treat the label as a planning hint,
not ground truth.

**Rebuild replaces every routed screen** (11 routes + 2 router-local pages)
plus the unrouted evidence/photo screens above.

## Widget-kit map

| File | Lines | Direct importers (lib) | Via barrel | Notes |
| --- | --- | ---: | ---: | --- |
| ui/pit.dart (barrel) | 8 | 28 | — | the de-facto kit entry point |
| ui/pit_tokens.dart | 102 | 7 (incl. router) | exported by pit.dart | token palette; router depends on it |
| ui/pit_theme.dart | 257 | 7 | exported | builds ThemeData on pit_tokens |
| ui/pit_controls.dart | 501 | 4 (pit_board/feedback/nav/surfaces) | exported | PitButton/PitIconButton/PitSheet |
| ui/pit_surfaces.dart | 527 | 1 (pit_board) | exported | PitPlate/PitRow |
| ui/pit_board.dart | 616 | 0 direct | exported | PitCarTile/PitItemRow/PitDecisionSheet |
| ui/pit_feedback.dart | 449 | 1 (pit_board) | exported | PitPill/PitEmpty/PitError/PitSkeleton |
| ui/pit_nav.dart | 243 | 0 direct | exported | PitBadge/PitNavItem |
| ui/pit_brand.dart | 79 | 0 direct | exported | brand mark ('TR' literal lives here) |
| ui/pit_dark.dart | 16 | 1 (photo_markup_page) | **not** in barrel | dark island for photo markup only |
| shared/technician_kit.dart | 1,023 | **0** | — | dead; deleted in T0 (proof: import+export grep over lib+test = 0) |

Overlaps: buttons exist three ways (PitButton, design_system `AppButton`
(router pages only), and per-screen privates `_DarkPrimaryButton` etc. in
photo_markup). Rows/tiles: PitRow/PitCarTile/PitItemRow/PitSectionTile plus
per-screen `_CaptureTile`, `_EvidenceTile`, `_BlockerRow`, `_WarningRow`,
`_InboxRow`, `_OperationRow`, `_TodayStatTile`. Pills: PitPill vs `_NavIconPill`
vs chip privates (`_SelectableChip`, `_ToolChip`). States: PitEmpty/PitError/
PitSkeleton vs `_BayLoadingSkeleton`, `_LoadingBody`, `_DecodeErrorState`.
Sheets: PitSheet/PitDecisionSheet vs EvidenceCaptureSheet,
EvidenceViewerSheet, `_BayFilterSheetBody`, ItemSheetFrame/Footer.

design_system widgets (`AppScaffold`/`AppButton`/`EmptyState`) appear only in
the two router-local pages — everywhere else UI is pit kit or raw Material.

## Debt table (T0-frozen; guards in test/hygiene_test.dart)

- **>400 lines (19 after T0 deletion):** assessment_screen 2052,
  inspection_models 1875\* (no-touch), item_sheet_view 1222,
  photo_markup_page 1079, offline_store 672\* (no-touch), summary_view 648,
  pit_board 616, bay_board 612, job_board_view 588, conflict_view 588,
  sync_view 530, pit_surfaces 527, evidence_upload_queue 518,
  job_board_page 516, summary_page 512, pit_controls 501, pit_feedback 449,
  technician_api 442\* (no-touch), sync_conflict_page 434.
  (\* = no-touch file; its allowlist entry can only shrink if scope changes.)
- **Raw colours:** `Color(0x` = 40 (pit_tokens 29, pit_dark 9,
  signature_screen 2). `Colors.*` = 8 total (7× transparent, 1 in pit_theme).
- **Material chrome:** AppBar 2 (both in no-touch technician_router.dart),
  CircularProgressIndicator 3 (photo_markup ×2, fieldwork viewer),
  MaterialPageRoute 3 (assessment_screen ×2, bay_home_page), ListTile 0, Card 0.
- **Raw label/title/hint literals:** 6 (sync_conflict_page 3,
  assessment_screen 1, profile_view 1, technician_router 1 — the router one
  is the 404 page's `title: '404'`).
- **Text literals:** 1 brand monogram ('TR', pit_brand) — allowlisted.
- **DateTime.now in tests:** was 4 sites; now only `test/support/clock.dart`
  (guard-enforced). fixtures.dart already pinned `fixedNow()` (2026-03-12
  10:15 Dubai); bay shots pinned to their own `_pinnedNow` (2026-12-01).
- **Dead files:** after deleting shared/technician_kit.dart and excluding
  entry files (main/app), conditional-import impls (`_io/_web/_stub`), and
  part files, the zero-importer check is clean (barrel exports count as
  references — pit_board/brand/nav are live through pit.dart).

## Offline / sync surface map

No-touch core: `offline/` (database, models, store 673 lines, sync_service),
wired in `technician_providers.dart`. UI consumers today:

| UI file | Needs from offline layer |
| --- | --- |
| features/inspection/evidence_upload_queue.dart | OfflineStore (draft evidence persistence) — the queue itself |
| features/inspection/assessment_screen.dart | store + syncService + queue status + connectivity |
| features/inspection/item_sheet_view.dart | EvidenceUploadQueue (photo/video enqueue) |
| features/jobs/bay_home_page.dart | syncQueueStatus, pendingOperations, syncService.syncAll on reconnect, connectivity |
| features/inspection/job_board_page.dart | pendingOperations, connectivity |
| features/shell/technician_shell.dart | syncQueueStatus badge |
| features/profile/profile_page.dart | syncQueueStatus, connectivity |
| features/profile/notification_inbox_page.dart | connectivity |
| features/review/summary_page.dart | offlineStore (completion payload), connectivity |
| features/sync/sync_screen.dart | queue status, pending ops, store, syncService, connectivity |
| features/sync/sync_conflict_page.dart | queue status, pending ops, store, connectivity |
| features/sync/sync_providers.dart | offlineStore |

Torque implication: every rebuilt screen gets its offline state (queued /
syncing / conflict / offline) from these same providers; no new data paths.

> T1.1 note: the palette was re-frozen to the shared family values
> (DESIGN.md § Family freeze). `pit_tokens.dart` now holds the legacy
> hexes pit screens still need (19, frozen in the hygiene guard) and dies
> with the last pit screen; un-rebuilt pit screens shifted colour to the
> family palette via the PitTokens aliases in T1.1 (goldens regenerated).

## Test inventory (56 dart files under test/ at T0 baseline)

16 golden/shots suites: auth/signin, baseline/baseline,
inspection/{evidence_capture, inbox, item_sheet, job_board, photo_markup,
vehicle_photo}, jobs/bay, profile/profile, review/{completed, signature,
summary}, shell/shell, sync/{conflict, sync}.
40 behaviour/unit files (rest), incl. infra (flutter_test_config,
support/fixtures, font_harness) and guards added in T0
(hygiene_test, l10n/key_parity_test).

Shots protect, by folder: signin (T1), baseline (queue-generation screens —
obsolete when queue gen is replaced in T3), inspection evidence/job/item/
photo (T3/T4), jobs/bay (T2), profile (T7), review (T5), shell (T1),
sync (T6).

**Flagged obsolete (delete in the named wave, never in T0):**
- `test/preview/pit_lane_proof_test.dart` — pit-kit proof; obsolete at T1.
- `test/baseline/baseline_shots_test.dart` — baseline generation; obsolete T3.
- `test/inspection/assessment_screen_test.dart` — assessment_screen (unrouted
  duplicate); obsolete T3.
- `test/audit/j10_audit_matrix_test.dart`, `test/auth/signin_audit_test.dart`
  — generation audits; obsolete at T8 cleanup.
Behaviour tests pinning contracts that survive (sync result/server conflict,
queue grouping/format, status fallback, evidence validation/compression,
router 404, checklist localization, shell behaviour) stay; their screens get
re-shot per wave, assertions re-pointed at Torque widgets then.

## No-touch findings (documented, not fixed)

1. `technician_router.dart` uses `AppBar` ×2 and design_system
   `AppScaffold/AppButton/EmptyState` for the unauthorized/404 pages, and
   hardcodes `title: '404'`. This conflicts with Torque rule 7 (no Material
   chrome) but the file is no-touch in T0; a later wave needs an explicit
   scope exception to restyle those two pages, or Torque accepts them as the
   one grandfathered surface (guard allowlists them today).
2. No-touch oversized files (inspection_models 1875, offline_store 672,
   technician_api 442) sit in the 400-line allowlist permanently unless the
   no-touch scope is renegotiated; the guard's exact-set assertion documents
   them as frozen debt, not shrinkable targets.
3. `pit_tokens.dart` is imported by the no-touch router — replacing the pit
   kit (T1) must keep a compatible `PitTokens` surface or coordinate a
   one-line router import change in that wave.

## T1 addendum (Torque kit, shell, sign-in)

Ratchets before → after T1 (guard-enforced; every number lower-or-equal):

| Ratchet | T0 | T1 |
| --- | ---: | ---: |
| `Color(0x` outside `torque_palette.dart` | 40 | **2** (signature_screen, T5) |
| `Colors.*` (word-boundary count) | 7 (+1 pit_theme false positive) | **0** |
| Material chrome (AppBar+CPI+MaterialPageRoute) | 2+3+3 | unchanged (router AppBars frozen) |
| Files > 400 lines | 19 | **19** (set unchanged; all new kit files < 400) |
| Features importing `pit_*` (migration allowlist) | 28 | **24** (shell + sign-in migrated; exact-set guard) |
| Tracked golden PNGs | 184 | **176** (16 old signin/shell shots deleted, 8 new Torque shots) |

Kit: `lib/src/ui/torque/` (palette = sole hex source; tokens + `context.torque`;
primitives split across primitives/buttons/field/states to respect the
400-line cap). `pit_tokens.dart` became a hex-free alias shim delegating to
Torque (router-facing motion members intact; router diff empty). Deleted:
`pit_brand.dart`, `pit_dark.dart` (colours moved to
`TorquePalette.fieldworkDark*` for photo markup until T4), sign-in view +
`pit_signin_*` widgets. Shell sync states available today: queued
(`syncQueueStatusProvider.pending+failed`), conflicts (same provider),
offline (`connectivityProvider`), syncing (any `SYNCING` op in
`pendingOperationsProvider`) — all rendered in the dock/rail status pill;
no state had to be faked or omitted.

## T3 addendum (shared agenda components + Torque job board)

Ratchets before → after T3 (guard-enforced; every number lower-or-equal):

| Ratchet | T2.5.1 | T3 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 18 | **16** (`job_board_page` split < 400; `job_board_view` deleted) |
| Features importing `pit_*` (migration allowlist) | 21 | **19** (job board migrated to Torque) |
| Tracked golden PNGs | — | 8 pit job-board goldens deleted, 5 new T3 goldens added (`_loading/_empty/_error/_complete/_photo_gate`); item-sheet + vehicle-photo backdrop goldens regenerated for the Torque board behind them |

Shared components extracted to `lib/src/ui/torque/torque_agenda.dart`:
`TorqueAgendaRow` (index column, image slot, title, secondary, trailing
chip-over-chevron column) and `TorqueSectionHeader` (panel title 16/22
w600 + tabular count). Bay board migrated onto both; the local
`BayAgendaRow`/`_SectionHeader` were deleted. Job board rebuilt in
Torque split (`job_header`, `job_section_tile`, `job_item_row`,
`job_photo_gate`, `job_next_action`, `job_format`, plus `job_board_body`
frame/photo-gate/review-sheet and `job_board_content` banners/sections/
items to respect the 400-line cap); `job_board_view.dart` deleted, and
the orphaned Pit `VehiclePhotoBanner`/`VehiclePhotoThumb` removed from
`vehicle_photo_gate.dart` (superseded by `job_photo_gate.dart`).
Sections tap model: **filter** (selecting a section shows only its
items). Entry photo gate is now a non-blocking banner; the full capture
gate opens only from the banner Add action or the header Retake thumb.
One new technician bundle key: `technicianJobEmptyChecklist` (en/ar/es/fr).

## T4 addendum (Torque item assessment: controller + sheet)

Ratchets before → after T4 (guard-enforced; every number lower-or-equal):

| Ratchet | T3.1 | T4 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 16 | **14** (`assessment_screen.dart` + `item_sheet_view.dart` deleted) |
| Features importing `pit_*` (migration allowlist) | 19 | **17** (item sheet migrated to Torque) |
| `Colors.*` / raw hex outside palette | 0 / 2 | unchanged |

The 2,052-line monolith died: `ItemAssessmentController` (pure Dart
state machine: result/issue values/measurements/notes/evidence,
typed validation reasons, save with injected saver/queuer seams),
payload builders (`item_payload.dart`), derived/validation logic
(`item_assessment_logic.dart` extensions), host seams
(`item_form_services.dart`), and Torque sections
(frame/result/issue/measurement/evidence+strip/notes/save-bar/
report-line/read-only/body/form). Notes are sent only when
`allowFreeTextNote` is true (server rejects otherwise); seeded
notes are stripped from the payload in that case. `photo_markup_page`
unchanged (T4b). QA-reviewer gate: REJECT → B1/B2/M1–M3 fixed →
re-review PASS (see commit report).

## T4b addendum (evidence pipeline in Torque)

Ratchets before → after T4b (guard-enforced; every number lower-or-equal):

| Ratchet | T4 | T4b |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 14 | **13** (`photo_markup_page` split < 400) |
| Features importing `pit_*` (migration allowlist) | 17 | **14** (capture sheet + markup rebuilt Torque-only; fieldwork viewer deleted) |
| CircularProgressIndicator (allowlist) | 2 (markup) | **0** (TorqueSkeleton) |
| `Colors.*` / raw hex outside palette | 0 / 2 | unchanged |

Capture sheet, evidence strip/queue panel, viewer and markup rebuilt
in Torque; capture/queue services unchanged. Markup split into
page/canvas/toolbar/painter/gestures with the legacy annotation
model and render pipeline preserved (width formula restored after
review: clamped proportional, ≈3px at phone sizes). Dark remains
only inside the markup photo viewport (DESIGN.md item 12).
QA-reviewer gate: REJECT → B1/B2/M1–M3 + minors fixed → PASS.

## T5 addendum (Torque review flow: summary, signature, completed)

Ratchets before → after T5 (guard-enforced; every number lower-or-equal):

| Ratchet | T4b | T5 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 13 | **11** (`summary_page`/`summary_view` split or deleted) |
| Features importing `pit_*` (migration allowlist) | 14 | **9** (all five review pit importers rebuilt Torque-only) |
| Raw `Color(0x)` outside palette | 2 (signature export) | **0** (Torque palette) |
| `Colors.*` / CircularProgressIndicator | 0 / 0 | unchanged |

One shared `ScoreGradeBlock` now renders the served score/grade on
summary and completed (legacy D4 gone; pinned by a cross-screen
equivalence test). Completed renders the served status only —
empty/unknown status shows the neutral "Status unavailable" chip,
never an invented status (legacy D5). No signature GET exists, so
completed's signature line is the served fact only (no
`SIGNATURE_MISSING` blocker ⇒ "Signature captured"); signer name and
time are not served to that screen and are not invented.
`signoff_screen.dart` is retained as a pure re-export shim because
the no-touch router imports it; `signature_screen.dart` remains the
router-facing host (state + submit logic unchanged) over the new
`signature_page`/`signature_pad_surface`/`signature_footer` split.
Carry-over A1: the markup toolbar's lone red dot is now a static
"Red" indicator label (signal red stays the only annotation colour).

## T6 addendum (Torque sync + conflicts, honest resolution semantics)

Ratchets before → after T6 (guard-enforced; every number lower-or-equal):

| Ratchet | T5 | T6 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 11 | **8** (sync_view/conflict_view/sync_conflict_page split or deleted) |
| Features importing `pit_*` (migration allowlist) | 9 | **5** (all sync files rebuilt Torque-only) |
| Raw `Color(0x)` outside palette / `Colors.*` / CPI | 0 / 0 / 0 | unchanged |

Resolution semantics, old vs new (one sentence each):

- **Old "Use server"** only flipped the conflict row to RESOLVED —
  the local assessment, the cached checklist item, and the queued
  operation were all left untouched while the UI claimed the
  workshop's version was loaded.
- **New "Use server"** writes the served assessment payload into
  the local assessment row and the cached checklist item, drops the
  queued local operation, and only then resolves the conflict.
- **Old "Keep mine"** immediately re-applied the local payload over
  the network (and failed the whole flow offline).
- **New "Keep mine"** adopts the server assessment's version as the
  new base version, re-queues the local payload as a new operation
  (deterministic idempotency key `resolve-keep-<conflictId>`), and
  resolves the conflict — the item shows as queued until the next
  sync applies it.

Implemented via two additive `OfflineStore` methods
(`resolveConflictUseServer`, `resolveConflictKeepMine`) under the
T6 scope exception; `sync_service.dart` is unchanged (the re-queued
operation flows through the existing sync path). Both methods are
idempotent no-ops on unknown/already-resolved ids and are covered
by engine tests against the in-memory database
(`test/sync/conflict_resolution_store_test.dart`). Keep-mine is
hidden when the conflict carries no parseable local payload.
Base-version note: the server inserts assessments at
version=0/server_revision=1 and increments both on update, so
`version == serverRevision - 1`; the payload's `version` is the
authoritative new base (fallback, when no payload survives:
`serverRevision - 1`, clamped at 0).

Also in T6: outbox cancel exists only for queued evidence
(`deleteLocalEvidence` removes blob + operation honestly);
assessment operations have no safe revert and are never offered
cancel. "Last synced" and "Synced today" are omitted — the store
exposes neither. Carry-overs: summary progress segments are
emerald-accent with segment total = item total (filled == assessed
exactly), and `ScoreGradeBlock` uppercases its eyebrow on both
screens ("GRADE"). Kit fix: `TorqueIconButton` now passes its
tooltip to `IconButton.tooltip` so the button's own semantics node
is labeled (the audit matrix caught the wrapper-Tooltip gap).
`sync_screen.dart` retains its filename because the no-touch
router imports it.

## T7 addendum (Torque profile, language sheet, inbox)

Ratchets before → after T7 (guard-enforced; every number lower-or-equal):

| Ratchet | T6 | T7 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 8 | **8** (unchanged — profile/inbox were never oversized) |
| Features importing `pit_*` (migration allowlist) | 5 | **2** (profile trio rebuilt Torque-only) |
| Raw `Color(0x)` outside palette / `Colors.*` / CPI | 0 / 0 / 0 | unchanged |

Remaining `pit_*` importers after T7 (both T8 sweep scope, not T7):
`features/inspection/assignment_invitation.dart` (whole Pit decision
screen) and `features/inspection/vehicle_photo_gate.dart` (Pit gate
chrome around the Torque capture sheet). The `pit_tokens.dart`
shim itself is imported only by the no-touch router.

Profile: identity card (initials avatar, served name with email
fallback, humanized served role, workshop), Language/Sync/Notifications
rows with real served state, danger Sign out behind
a Torque confirm sheet, session-loading skeleton, sync-row error
that still navigates, offline banner. No app-version row: this app
has no package-info dependency, so none is hardcoded.

Language sheet lists exactly the manifest languages (native name +
code + RTL/LTR pill, check on active); selection goes through the
existing `useLanguage` controller (persists via the UI-message
cache), closes, and toasts the chosen native name; direction flips
live (pinned by test).

Inbox items are mapped once into a typed `InboxItemViewModel`
(id/title/body/icon/createdAt/timeLabel/unread) in `inbox_format`;
row time is the absolute localized label (`EEE d MMM · HH:mm` from
the served Dubai wall time), a pure function of the served
timestamp, so goldens cannot drift with the run date. Relative
buckets remain available only through `inboxTimeLabel(now:)`, the
single injected-clock helper. Tap marks read and opens nothing
(there is no detail screen); mark-all-read confirms above three
unread and loops the existing per-item `markRead` (no bulk endpoint
exists in the client API); load-more is scroll-triggered with a
skeleton footer and an error retry row.

## T8 addendum (final sweep: last Pit screens, pit kit deleted, handover)

Ratchets before → after T8 (guard-enforced):

| Ratchet | T7 | T8 |
| --- | ---: | ---: |
| Files > 400 lines (oversized allowlist) | 8 | **4** (only models/store/API/queue logic files remain; the 4 pit kit files left with the deletion) |
| Features importing `pit_*` (migration allowlist) | 2 | **0** (allowlist empty; `vehicle_photo_gate` + `assignment_invitation` rebuilt in Torque) |
| Raw `Color(0x)` outside palette | 0 (+19 frozen in `pit_tokens.dart`) | **0** (holdout deleted with the kit; `torque_palette.dart` is the only hex source) |
| `Colors.*` / CPI | 0 / 0 | unchanged |

`vehicle_photo_gate.dart` and `assignment_invitation.dart` were the
last Pit screens; both are rebuilt in Torque with behaviour, keys,
and flows preserved (capture→upload→complete with progress/retry;
accept/decline with reason-required sheet). The router's single
deliberate edit swaps `PitTokens` motion refs for `TorqueTokens`
(values were already aliased to Torque, so transitions are
identical). Deleted with the kit: preview harness
(`test/preview/`), baseline shots (`test/baseline/` — photo-markup
duplicated by the T4b shots, 404 page is router-local), the KILL-
flagged audit tests (`j10_audit_matrix_test`, `signin_audit_test`),
and every orphan screenshot/golden found by the T8 cross-check
(115 PNGs remain, all referenced; `test/**/failures/` ignored and
empty on disk). Final state: 0 pit imports anywhere, oversized
allowlist = 4 logic files, suite green with reproducible goldens.
