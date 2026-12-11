# Screen Map — Technician App

> **Superseded (T0 freeze):** the technician rebuild now lives in
> `docs/redesign/technician/` (AUDIT / DESIGN "Torque" / KILL waves T1–T8).
> This v2 map is kept as historical evidence only — do not build against it.

Source of truth: `client/apps/technician_app/lib/src/technician_router.dart`

## Routed Surfaces

| Route | Widget Class | File Path | Shell / Push | Evidence |
| --- | --- | --- | --- | --- |
| `/signin` | `TechnicianSignInPage` | `lib/src/features/auth/signin/technician_sign_in_page.dart` | Full-screen | `baseline/screens/auth/signin_*.png` |
| `/jobs` | `TechnicianJobsCleanPage` | `lib/src/features/jobs/technician_jobs_clean_page.dart` | Inside `TechnicianShell` (tab 0) | `baseline/screens/jobs/shift_*.png` |
| `/profile` | `TechnicianProfilePage` | `lib/src/features/profile/profile_page.dart` | Inside `TechnicianShell` (tab 1) | `baseline/screens/profile/profile_*.png` |
| `/sync` | `TechnicianSyncPage` | `lib/src/features/sync/sync_screen.dart` | Full-screen push | `baseline/screens/sync/sync_*.png` |
| `/sync/conflicts/:id` | `TechnicianConflictPage` | `lib/src/features/sync/sync_conflict_page.dart` | Full-screen push | `baseline/screens/sync/conflict_*.png` |
| `/jobs/:id` | `TechnicianWorkspacePage` | `lib/src/features/inspection/technician_workspace_page.dart` | Full-screen push | GAP (no golden) |
| `/jobs/:id/items/:itemCode` | `TechnicianItemPage` | `lib/src/features/inspection/assessment_screen.dart` | Full-screen push | GAP (no golden) |
| `/jobs/:id/summary` | `TechnicianSummaryPage` | `lib/src/features/review/signoff_screen.dart` | Full-screen push | `baseline/screens/review/summary_*.png` |
| `/jobs/:id/signature` | `TechnicianSignaturePage` | `lib/src/features/review/signature_screen.dart` | Full-screen push | `baseline/screens/review/signature_*.png` |
| `/jobs/:id/completed` | `TechnicianCompletedPage` | `lib/src/features/review/technician_completed_page.dart` | Full-screen push | GAP (no golden) |
| `/unauthorized` | `_TechnicianUnauthorizedPage` | `lib/src/technician_router.dart` | Full-screen | GAP (no golden) |
| `404` (`errorBuilder`) | `_TechnicianNotFoundPage` | `lib/src/technician_router.dart` | Full-screen | `baseline/screens/states/not_found_390.png` (Tier B) |

## Inline / Pushed-Not-Routed Surfaces

| Surface | Widget / File | Reachability | Evidence |
| --- | --- | --- | --- |
| Dock + Rail | `TechnicianShell` (`lib/src/features/shell/technician_shell.dart`) | Wraps `/jobs`, `/profile` | `baseline/screens/shell/shell_*.png` |
| Photo markup | `PhotoMarkupPage` (`lib/src/features/inspection/photo_markup_page.dart`) | `Navigator.push` from item screen | `baseline/screens/inspection/photo_markup_390.png` (Tier B) |
| Notification inbox | `NotificationInboxPage` (`lib/src/features/profile/notification_inbox_page.dart`) | `Navigator.push` only from Profile today; not deep-linkable (reason J14 adds `/inbox`) | GAP |
| Vehicle photo gate | `VehiclePhotoGate` (`lib/src/features/inspection/...`) | Inline in workspace | GAP |
| Evidence capture sheet | `EvidenceCaptureSheet` | Modal bottom sheet | GAP |
| Evidence viewer | `EvidenceViewer` | Modal/push | GAP |
| Language sheet | `LanguageSheet` | Modal bottom sheet | GAP |
| Queue filter sheet | `QueueFilterSheet` | Modal bottom sheet | GAP |
| Assignment invitation | `AssignmentInvitation` | Inline/modal | GAP |
| Photo-gate banner | `PhotoGateBanner` | Inline banner | GAP |
