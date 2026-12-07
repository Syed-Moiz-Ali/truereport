# Defect Register — Technician App (J0 Baseline)

| ID | Sev | Area | Title | File:line | Status / Evidence | Fix job |
| --- | --- | --- | --- | --- | --- | --- |
| D1 | S2 | Jobs | `/jobs` pagination capped at 50 (`_page` never advances) | `lib/src/features/jobs/technician_jobs_clean_page.dart:38,43,75,106` | **CONFIRMED**: `_pageSize = 50` and `_page` is only ever set to `0`. | J4 |
| D2 | S3 | Jobs | Two-column layout unreachable between 1000 and 1180px | `lib/src/features/jobs/queue/fieldwork/jobs_board.dart:294,324` | **CONFIRMED**: `boardMax = screenWidth >= 1180 ? 1132.0 : 760.0` while `wide = constraints.maxWidth >= 1000`. | J4 |
| D3 | S3 | Nav | Tapping avatar/profile from `/jobs` pushes second shell | `lib/src/features/jobs/technician_jobs_clean_page.dart:348` | **CONFIRMED**: `onProfile: () => context.push('/profile')`. | J2 |
| D4 | S2 | Review | Summary vs Completed grade mismatch (`85/B` vs `85/A`) | `lib/src/features/review/signoff_screen.dart:200`, `technician_completed_page.dart:73` | **REFUTED as UI mapping bug**: Both screens read `summary.gradeCode` directly. Any mismatch comes from upstream data/fixtures. **Action**: J8 and J10 must share one score/grade component; grade is server-owned; null renders a keyed 'Not graded'; no client computation. | J8/J10 |
| D5 | S2 | Review | Completed has no loading/error state and invents `PENDING_REVIEW` | `lib/src/features/review/technician_completed_page.dart:40` | **CONFIRMED**: `final statusCode = status.isEmpty ? 'PENDING_REVIEW' : status;` with no loading/error branch. | J10 |
| D6 | S3 | Inbox | Notification inbox off-language, bare spinner, hardcoded `+4h`/`GST` | `lib/src/features/profile/notification_inbox_page.dart:24,28,70,71,79` | **CONFIRMED**: Material `AppBar`/`ListTile`, `CircularProgressIndicator()`, `add(const Duration(hours: 4))`, `type.replaceAll('_', ' ')`. | J14 |
| D7 | S2 | Sync | Conflict detail offers only "Use server" and leaks raw enum | `lib/src/features/sync/sync_conflict_page.dart:174` | **CONFIRMED**: `'${serverNote.state}'` rendered directly. | J12 |
| D8 | S4 | Sync | Sync and conflict surface internal IDs as `Job #<id>` | `lib/src/features/sync/sync_conflict_page.dart:199`, `sync_screen.dart:264` | **CONFIRMED**: `_jobRef` formats internal IDs as `Job #<id>`. | J11/J12 |
| D9 | S4 | Auth | Sign-in is dark surface vs light app | `lib/src/features/auth/signin/technician_sign_in_page.dart` | **CONFIRMED** by `signin_390.png` vs `shell_390.png`. | J3 |
| D10 | S3 | Layout | Breakpoints disagree across surfaces | Multiple files | **CONFIRMED**: Shell 900, Jobs 1000/1180, Workspace 1020, Item+Summary 720, Profile 620, Completed/404 520, Photo gate 460. | J2-J14 |
| A1 | S2 | A11y | `FieldworkTicks` gives 30 ticks ~10px-wide targets (<44x44) | `lib/src/features/inspection/fieldwork/fieldwork_ui.dart:279` | **CONFIRMED**: `FieldworkTicks` lays out 30 `Expanded` children. | J5 |
| A2 | S3 | A11y | `FieldworkPill` announces label twice | `lib/src/features/inspection/fieldwork/fieldwork_ui.dart:160` | **CONFIRMED**: `Semantics` + child `Text`. | J5 |
| A3 | S3 | A11y | `FieldworkBar` exposes label but no value | `lib/src/features/inspection/fieldwork/fieldwork_ui.dart:215` | **CONFIRMED**: `Semantics` has `label` without `value`. | J5 |
| A4 | S3 | A11y | `FieldworkPress`/`FieldworkButton` ignore `ReduceMotion` | `lib/src/features/inspection/fieldwork/fieldwork_ui.dart:354,452` | **CONFIRMED**: No `ReduceMotion` check in `fieldwork_ui.dart`. | J15 |
| X1 | S4 | Dup | Four plate badges | Jobs, Workspace, Review, Queue | **CONFIRMED** | J4-J8 |
| X2 | S4 | Dup | Three private state panels in Fieldwork + legacy queue | Fieldwork & Queue | **CONFIRMED** | J15 |
| X3 | S4 | Dup | Two label/value recipes (`ReviewReceipt` vs `FieldworkValues`) | Review & Fieldwork | **CONFIRMED** | J8 |
| X4 | S4 | Dup | Parallel button/chip/card systems | `AppButton`, `FieldworkButton`, `QueueButton`, `AppCard`, `FieldworkCard` | **CONFIRMED** | J2-J14 |
| X5 | S4 | Dup | Two copies of `_jobRef` | `sync_conflict_page.dart:199`, `sync_screen.dart:264` | **CONFIRMED** | J11/J12 |
| X6 | S4 | Dead | Dead `JobsQueuePage` still compiled and tested | `lib/src/features/jobs/queue/jobs_queue_page.dart:30`, `test/jobs/queue_primitives_test.dart` | **CONFIRMED** | J4 |
| G1 | S3 | QA | Missing goldens for hub, item, markup, completed, inbox, 404/unauth, dock badge, 1180 jobs | `test/` | **CONFIRMED** (Tier B added `photo_markup_390` and `not_found_390`). | J16 |
| G2 | S3 | QA | No test for >50 jobs, stale golden failures, 200% text | `test/` | **CONFIRMED** (`shift_shots_test.dart` has 3 failing goldens). | J16 |
