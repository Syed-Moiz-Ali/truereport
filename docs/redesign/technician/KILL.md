# Technician — replacement plan (T1–T8)

Each wave replaces screens on the Torque brief (`DESIGN.md`), deletes the
generation it replaces, re-shots goldens, lowers guard allowlists, and lands
as one commit with analyze + full suite green. No wave adds endpoints,
changes the offline store, or touches the no-touch list below.

## No-touch list (verbatim scope rule for every wave)

MUST NOT change:
- `lib/src/offline/**` (database, models, store, sync_service)
- `lib/src/technician_api.dart`
- `lib/src/technician_providers.dart`
- `lib/src/technician_router.dart` (existing paths, ShellRoute,
  technicianRedirect guard)
- `lib/src/inspection_models.dart`
- `client/packages/**` (auth, api_client, core, design_system, domain, l10n,
  reference_data)
- `server/**` (no endpoint, no bundle change in T0)

Known friction (see AUDIT § no-touch findings): the router's two
design-system/AppBar pages and its `pit_tokens` import are grandfathered;
T1 must keep `PitTokens` compatible or take an explicit one-line scope
exception for the router import.

## Waves

| Wave | Replaces (screens) | Deletes when replaced | Guards |
| --- | --- | --- | --- |
| T1 | Sign-in; shell; Torque foundation (tokens/theme/primitives) | `features/auth/signin/widgets/pit_signin_*`, old `ui/pit_theme.dart`/`pit_tokens.dart` shapes (names kept or compat-shimmed for router), `test/preview/pit_lane_proof_test.dart` | hex/Colors counts drop; pit barrel importers migrate |
| T2 | Bay home (`/jobs`) | `features/jobs/bay_board.dart`, `bay_filter_sheet.dart` (old bodies), jobs/index duplicates | bay shots re-shot; oversized bay_board exits allowlist |
| T3 | Job board + item sheet (`/jobs/:id`, `/jobs/:id/items/:code`) | `features/inspection/job_board_view.dart`, `item_sheet_view.dart` (1,222), unrouted `assessment_screen.dart` (2,052), `finding_note.dart`, `assignment_invitation.dart`, baseline/assessment tests flagged in AUDIT | biggest wins: 3 oversized files exit |
| T4 | Evidence capture, photo markup, vehicle gate (fieldwork) | `evidence_capture_sheet.dart`, `fieldwork/fieldwork_evidence_viewer.dart`, `photo_markup_page.dart` (+ `ui/pit_dark.dart` island), `vehicle_photo_gate.dart`; `evidence_upload_queue.dart` moves behind new UI (feature file, not offline core) | CPI + MaterialPageRoute counts → 0 in these files |
| T5 | Review flow (summary → signature → completed) | `features/review/summary_page.dart`, `summary_view.dart`, `signature_screen.dart`, `signature_view.dart`, `signature/signature_pad.dart`, `signoff_screen.dart`, `completed_view.dart`, `technician_completed_page.dart` | review shots re-shot ×3 screens |
| T6 | Sync + conflicts (`/sync`, `/sync/conflicts/:id`) | `features/sync/sync_screen.dart`, `sync_view.dart`, `sync_conflict_page.dart`, `conflict_view.dart`, `sync_format.dart`, `sync_providers.dart` (UI-face only; offline core untouched) | offline-state shots prove Torque rule 5 |
| T7 | Profile + inbox (`/profile`, `/inbox`) | `features/profile/profile_page.dart`, `profile_view.dart`, `notification_inbox_page.dart`, `inbox_view.dart`, `inbox_format.dart` | profile/inbox shots re-shot |
| T8 | Cleanup sweep | remaining `ui/pit_*` files not already deleted, `test/audit/j10_audit_matrix_test.dart`, `test/auth/signin_audit_test.dart`, any leftover generation duplicates found by the dead-file guard | allowlists at/near zero; AUDIT debt table closed out |

## Decisions (T4/T4b)

- **Last-item hand-off is deliberate:** saving the final checklist item
  closes the sheet back to the job board (pop), it does not route to
  `/summary` — the board gates summary/sign-off. Legacy behaviour,
  preserved through T4.

## Rules per wave

- Delete only what the wave's replacement makes unreachable (import graph
  proof in the wave report, as in T0).
- Tests protecting replaced screens are deleted or re-pointed in the same
  wave (AUDIT flags the known-obsolete set).
- Goldens: regenerate only the rebuilt screens' shots; a red golden outside
  the wave's screens blocks the wave.
- Hygiene/parity allowlists only shrink; a wave that cannot lower its
  target count says why in its report.
