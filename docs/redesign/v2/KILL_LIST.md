# Kill List — Technician App Redesign

## Constraint: Shared `design_system`
`client/packages/design_system` is shared with `workshop_admin_app` and `platform_admin_app`. Technician-only colour/type work MUST be app-scoped (new `ThemeExtension` or additive tokens), never a breaking change to shared tokens.

## Router Note
`lib/src/technician_router.dart` may be extended **ADDITIVELY** (a new `/inbox` route and sync badge data), but existing paths, `ShellRoute` structure, and `technicianRedirect` must not change.

## Files that MUST NOT be touched
- `lib/src/technician_api.dart`
- `lib/src/technician_providers.dart`
- `lib/src/technician_router.dart` (existing paths, `ShellRoute` structure, and `technicianRedirect` guard)
- `lib/src/inspection_models.dart`
- `lib/src/offline/**` (database, models, store, sync service)
- `client/packages/**` (domain, api_client, auth, l10n, reference_data, shared design_system)

## Per-Screen Replacement & Deletion Plan

| Screen / Area | Files to REPLACE (presentation) | Widgets / Files to DELETE (duplicates / dead) |
| --- | --- | --- |
| Shell & Nav | `lib/src/features/shell/technician_shell.dart`, `lib/src/features/shell/fieldwork/shell_nav.dart` | — |
| Sign-in | `lib/src/features/auth/signin/technician_sign_in_page.dart`, `technician_sign_in_view.dart`, `signin_backdrop.dart`, `signin_field.dart`, `signin_primary.dart`, `signin_sheet.dart`, `signin_statement.dart`, `signin_meta_row.dart`, `signin_error_row.dart`, `signin_tokens.dart` | Local dark hex tokens |
| Jobs | `lib/src/features/jobs/technician_jobs_clean_page.dart`, `lib/src/features/jobs/queue/fieldwork/jobs_board.dart` | `lib/src/features/jobs/queue/jobs_queue_page.dart`, `queue/jobs_queue_primitives.dart`, `queue/widgets/**`, `queue/deck/**`, `queue/jobs_queue_style.dart`, `test/jobs/queue_primitives_test.dart`, `_JobsPlate` |
| Inspection Hub | `lib/src/features/inspection/technician_workspace_page.dart`, `lib/src/features/inspection/fieldwork/fieldwork_workspace.dart`, `lib/src/features/inspection/fieldwork/fieldwork_ui.dart` | `_Plate` in workspace |
| Item Assessment | `lib/src/features/inspection/assessment_screen.dart`, `lib/src/features/inspection/fieldwork/fieldwork_item.dart`, `fieldwork_results.dart`, `fieldwork_issue_fields.dart`, `fieldwork_evidence.dart`, `fieldwork_evidence_viewer.dart`, `fieldwork_mark_prompt.dart` | — |
| Photo Markup | `lib/src/features/inspection/photo_markup_page.dart` | — |
| Summary | `lib/src/features/review/signoff_screen.dart`, `lib/src/features/review/fieldwork/review_ui.dart`, `lib/src/features/inspection/clean_conflict_panel.dart` | `_Plate` in review |
| Signature | `lib/src/features/review/signature_screen.dart`, `lib/src/features/review/fieldwork/signature_ui.dart`, `lib/src/features/review/signature/signature_pad.dart` | — |
| Completed | `lib/src/features/review/technician_completed_page.dart`, `lib/src/features/review/fieldwork/completed_ui.dart` | — |
| Sync & Conflict | `lib/src/features/sync/sync_screen.dart`, `lib/src/features/sync/fieldwork/sync_board.dart`, `lib/src/features/sync/sync_conflict_page.dart`, `lib/src/features/sync/fieldwork/conflict_board.dart` (`sync/sync_format.dart` format helpers may be reused) | Duplicate `_jobRef` |
| Profile & Inbox | `lib/src/features/profile/profile_page.dart`, `lib/src/features/profile/fieldwork/profile_board.dart`, `lib/src/features/profile/notification_inbox_page.dart` | — |

## Duplicates to Unify
- Plate badge (4 copies: `_JobsPlate`, `_Plate` in workspace, `_Plate` in review, `QueuePlate`)
- State panel (3 private copies in Fieldwork + legacy queue)
- Label/value recipe (`ReviewReceipt` vs `FieldworkValues`)
- `_jobRef` (2 copies: `sync_conflict_page.dart`, `sync_screen.dart`)
- Parallel button/chip/card systems (`AppButton`, `FieldworkButton`, `QueueButton`, `_DarkTextButton`; `FieldworkCard`, `AppCard`, `TechnicianModuleCard`)
