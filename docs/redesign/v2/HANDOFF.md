# Technician App — Engineering Handoff (Pit Lane v2)

## 1. What This App Is & Core Flow
The TrueReport Technician App (`client/apps/technician_app`) is the Flutter client used by workshop inspection technicians in the bay to execute vehicle inspections offline-first and hand them over for review.

**Core Flow (5 steps):**
1. **Sign In (`/signin`)**: Technician authenticates via email/password (`AuthController`), with offline notice and EN/AR language toggle.
2. **Bay Home (`/jobs`)**: Paginated work queue grouped into Live, Later today, and Done today, with search and status filter sheet.
3. **Inspection Hub (`/jobs/:id`) & Item Sheet (`/jobs/:id/items/:itemCode`)**: Vehicle cover photo gate, checklist sections, item pass/defect/severity/score/structured-selections & generated report-line preview, source-only photo/video/document evidence capture, and dark-room photo markup.
4. **Sign-Off Gate (`/jobs/:id/summary` -> `/signature` -> `/completed`)**: Server-owned score/grade/safety-cap gate with blocker deep links, customer signature capture, and handover receipt.
5. **Outbox & Account (`/sync`, `/sync/conflicts/:id`, `/profile`, `/inbox`)**: Humanized offline outbox grouped by vehicle, side-by-side conflict resolution, technician pass card, language picker, and notification inbox.

---

## 2. Information Architecture & Routes
Defined in `lib/src/technician_router.dart` (`technicianRouterProvider`, guarded by `technicianRedirect`):

| Route | Screen | Shell | Owns |
| --- | --- | --- | --- |
| `/signin` | `TechnicianSignInPage` | No | Auth login, offline notice, language toggle |
| `/jobs` | `TechnicianBayPage` | Yes (Tab 0) | Paginated job queue, filter sheet, live job jump |
| `/profile` | `TechnicianProfilePage` | Yes (Tab 1) | Inverted identity pass, sync summary, inbox badge, language sheet, sign out |
| `/inbox` | `NotificationInboxPage` | No (push) | Deep-linkable notification list, unread count, mark-read, tap-to-job |
| `/sync` | `TechnicianSyncPage` | No (push) | Offline outbox grouped by vehicle, retry, conflict banner |
| `/sync/conflicts/:id` | `TechnicianConflictPage` | No (push) | Side-by-side comparison, sticky workshop-wins action bar |
| `/jobs/:id` | `TechnicianJobBoardPage` | No (push) | Cover photo gate/banner/thumb, invitation, checklist sections |
| `/jobs/:id/items/:itemCode` | `ItemSheetPage` | No (modal) | Verdict, defect details, evidence strip, capture/viewer/markup |
| `/jobs/:id/summary` | `TechnicianSummaryPage` | No (push) | Server score/grade/safety cap, blockers, complete action |
| `/jobs/:id/signature` | `TechnicianSignaturePage` | No (push) | Customer name, signature pad, read-only signed state |
| `/jobs/:id/completed` | `TechnicianCompletedPage` | No (push) | Handover receipt, server status/score/grade, back to jobs |
| `/unauthorized`, `404` | `_TechnicianUnauthorizedPage`, `_TechnicianNotFoundPage` | No | Role mismatch / unknown path fallback |

---

## 3. Design System ("Pit Lane")
- **App-scoped theme**: `lib/src/ui/pit_tokens.dart`, `pit_theme.dart`, `pit_surfaces.dart`, `pit_controls.dart`, `pit_feedback.dart`, `pit_board.dart`, `pit.dart`. Installed in `lib/app.dart` via `buildPitTheme(AppTheme.build())` without modifying shared `client/packages/design_system`.
- **One dark exception**: `lib/src/ui/pit_dark.dart` (`FieldworkDark`) is used **only** by `photo_markup_page.dart` so the inspected photo is the brightest element on screen. Everything else uses Pit Light (`canvas #F5F4EF`, `surface #FFFFFF`, `inverse #1B1E18` for the profile pass card only).
- **Radii / Spacing / Type**: Controls `14`, Cards `16`, Chips/Pills `999`, Plates `8`. Spacing scale `4/8/12/16/20/24/32/40`. Tabular figures & LTR `Directionality` on numbers, plates, and clock times.
- **One-primary rule**: Every screen/sheet has a single primary `PitButton` (`56px`); secondary actions use `tonal`, `ghost`, `text`, or `dangerText` (`48px`).

---

## 4. How to Run & Test
```powershell
# 1. Install dependencies (from client/)
cd E:\syed_moiz_ali\bitlogix\truereport\client
flutter pub get

# 2. Run web app against local API
cd E:\syed_moiz_ali\bitlogix\truereport\client\apps\technician_app
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080

# 3. Analyze & run full test suite
flutter analyze
flutter test

# 4. Update goldens for a specific shot file (when UI intentionally changes)
flutter test test\profile\profile_shots_test.dart --update-goldens
```
- **Backend warning**: Do not run the dev seeder against a live database with inspection data unless a reset is intended; tests run fully offline via provider overrides and real-font golden harnesses (`test/flutter_test_config.dart`).
- **Evidence folders**: `docs/redesign/v2/evidence/J0` through `J10` (`J10` holds the final golden PNGs from `test/{auth,shell,jobs,preview}/screenshots` and `test/{inspection,review,sync,profile}/goldens`, plus `QA_REPORT.md`; `docs/redesign/v2/baseline` holds the separate J0 baseline).

---

## 5. Deleted / Replaced Legacy Code
- Replaced the Fieldwork UI stack (`fieldwork_ui.dart`, `profile_board.dart`, `sync_board.dart`, `conflict_board.dart`, `review_ui.dart`, `signature_ui.dart`, `completed_ui.dart`, `jobs_board.dart`, `fieldwork_workspace.dart`, `fieldwork_item.dart`, legacy `JobsQueuePage`) with Pit Lane views (`*_view.dart`) and `lib/src/ui/pit_*.dart`.
- Replaced Material `AppBar`/`ListTile` notification inbox with Pit Lane `InboxView` + `/inbox` route + shared `technicianNotificationsProvider` in `technician_providers.dart`.
- Moved `FieldworkDark` to `lib/src/ui/pit_dark.dart` and deleted `fieldwork_ui.dart`.
- Kept `fieldwork_evidence_viewer.dart` (already rewritten in Pit Lane in J6b, updated to `dangerText` in J10).

---

## 6. Test Map
- **Audit & Matrix**: `test/audit/j10_audit_matrix_test.dart` (360–1440 breakpoints, AR/RTL, 200%, Flutter a11y guidelines, F1/F4/F6/F7 pins).
- **Auth / Sign-in**: `test/auth/signin_audit_test.dart`, `signin_shots_test.dart`, `logout_headers_test.dart`.
- **Shell & Router**: `test/shell/shell_test.dart`, `shell_shots_test.dart`, `router_404_test.dart`.
- **Bay & Jobs**: `test/jobs/bay_page_test.dart`, `bay_shots_test.dart`, `status_fallback_test.dart`.
- **Inspection / Item / Evidence / Photo**: `test/inspection/job_board_*`, `item_sheet_*`, `evidence_*`, `photo_markup_*`, `vehicle_photo_*`.
- **Review / Sign-off**: `test/review/summary_*`, `signature_*`, `completed_*`.
- **Sync & Conflict**: `test/sync/sync_page_test.dart`, `sync_board_test.dart`, `sync_shots_test.dart`, `conflict_shots_test.dart`, `server_conflict_test.dart`.
- **Profile & Inbox**: `test/profile/profile_page_test.dart`, `profile_shots_test.dart`, `test/notification_inbox_test.dart`, `test/inspection/inbox_shots_test.dart`.

---

## 7. Known Gaps & Owners (S3/S4 Only)
1. **Conflict "Keep my version" (Backend + Sync Owner, S3)**: **Closed (J11)** — `POST /api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` (`KEEP_LOCAL` / `USE_SERVER`) + client `"Keep my version"` re-applies `clientPayloadJson` (with queued `SyncOperation` fallback) over `serverRevision`, retries once on 409, and resolves the conflict.
2. **Inbox Pagination (Backend Owner, S4)**: **Closed (J11)** — `GET /api/v1/technician/notifications/paged` returns `NotificationPageDto` (`items`, `page`, `size`, `total`, `totalPages`, `unread`); client `TechnicianInboxController` paginates (`Load more`), shares `unread` with Profile, and keeps flat `/notifications` unchanged.
3. **Generated Report Line (J12)**: Technician notes are generated from structured selections (`FindingNoteComposer` + `finding_note.dart`); free text is intentionally absent; the report now shows the finding (`location/component/issue/action/urgency`). ES/FR report lines use English option labels until `OPTION_VALUE` translations are `REVIEWED` in the language module; re-issuing a report in another language keeps the original generated line.
4. **`PitTheme.type` Extension Lookup (Client UI Owner, S4)**: `PitTheme.type` shadows `ThemeExtension.type`, so `Theme.of(context).extension<PitTheme>()` returns `null` and `context.pit` falls back to `PitTheme.from(Theme.of(this))`. Functional behaviour is unaffected; renaming `PitTheme.type` to `typography` in a future refactor will enable cached `extension<PitTheme>()` lookup.
5. **Native Arabic Copy Review (Localization Owner, S4)**: All EN/AR keys are populated; native workshop Arabic review recommended prior to store release. Dark mode is intentionally absent per `DESIGN_CONTRACT.md` (only `photo_markup_page.dart` uses `FieldworkDark`).

---

## 8. Sign-Off
- **Date**: 2026-12-08
- **Commit**: `5910a6b3` (uncommitted J9 + J10 workspace)
- **Status**: **PASS**
- **Commands Run**:
  - `flutter analyze` -> `No issues found! (ran in 9.4s)`
  - `flutter test` -> `00:47 +358: All tests passed!`
