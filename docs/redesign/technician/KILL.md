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
| T1 ✓ `620d1c28` (+T1.1 `f62fa53f`) | Sign-in; shell; Torque foundation (tokens/theme/primitives) | `features/auth/signin/widgets/pit_signin_*`, old `ui/pit_theme.dart`/`pit_tokens.dart` shapes (names kept or compat-shimmed for router), `test/preview/pit_lane_proof_test.dart` (deleted T8) | hex/Colors counts drop; pit barrel importers migrate |
| T2 ✓ `d2321e0e` (+T2.5 `5f7c4b2d`, T2.5.1 `52a43bde`) | Bay home (`/jobs`) | `features/jobs/bay_board.dart`, `bay_filter_sheet.dart` (old bodies), jobs/index duplicates | bay shots re-shot; oversized bay_board exits allowlist |
| T3 ✓ `721bc6fe` (+T3.1 `5a91a816`) | Job board + item sheet (`/jobs/:id`, `/jobs/:id/items/:code`) | `features/inspection/job_board_view.dart`, `item_sheet_view.dart` (1,222), unrouted `assessment_screen.dart` (2,052), `finding_note.dart`, `assignment_invitation.dart` (rebuilt T8, see below), baseline/assessment tests flagged in AUDIT | biggest wins: 3 oversized files exit |
| T4 ✓ `faf0862b` (+T4b `0789a347`) | Evidence capture, photo markup, vehicle gate (fieldwork) | `evidence_capture_sheet.dart`, `fieldwork/fieldwork_evidence_viewer.dart`, `photo_markup_page.dart` (+ `ui/pit_dark.dart` island), `vehicle_photo_gate.dart` (rebuilt T8, see below); `evidence_upload_queue.dart` moves behind new UI (feature file, not offline core) | CPI + MaterialPageRoute counts → 0 in these files |
| T5 ✓ `f38e8c11` | Review flow (summary → signature → completed) | `summary_view.dart`, `signature_view.dart`, `signature/signature_pad.dart`, `completed_view.dart` deleted; `summary_page.dart`/`signature_screen.dart`/`technician_completed_page.dart` rebuilt in place (router-facing names kept); `signoff_screen.dart` retained as a pure re-export shim because the no-touch router imports it | review shots re-shot ×3 screens |
| T6 ✓ `342dfcb0` | Sync + conflicts (`/sync`, `/sync/conflicts/:id`) | `sync_view.dart`, `conflict_view.dart` deleted; `sync_screen.dart`/`sync_conflict_page.dart` rebuilt in place (router-facing names kept); `sync_format.dart` rewritten pit-free; `sync_providers.dart` kept (UI-face providers, still used) | offline-state shots prove Torque rule 5 |
| T7 ✓ `d6afcb95` | Profile + inbox (`/profile`, `/inbox`) | `profile_view.dart`, `inbox_view.dart` deleted; `profile_page.dart`/`notification_inbox_page.dart` rebuilt in place (router-facing names kept); `inbox_format.dart` rewritten (typed view model) | profile/inbox shots re-shot |
| T8 ✓ (this commit) | Cleanup sweep | last two Pit screens rebuilt (`vehicle_photo_gate.dart`, `assignment_invitation.dart`); entire `ui/pit_*` kit deleted (router motion-token swap only); `test/audit/j10_audit_matrix_test.dart`, `test/auth/signin_audit_test.dart`, `test/preview/`, `test/baseline/` deleted; orphan screenshots/goldens swept (cross-check: 0 unreferenced PNGs) | pit allowlist empty; oversized = 4 logic files; AUDIT debt table closed out (see AUDIT T8 addendum) |

## Decisions (T4/T4b)

- **Last-item hand-off is deliberate:** saving the final checklist item
  closes the sheet back to the job board (pop), it does not route to
  `/summary` — the board gates summary/sign-off. Legacy behaviour,
  preserved through T4.

## Decisions (T5–T8, final)

- **T5 router-facing filenames kept** (`summary_page.dart` via the
  `signoff_screen.dart` shim, `signature_screen.dart`,
  `technician_completed_page.dart`): the router is no-touch outside
  T8's motion import, and it imports those paths. The shim is a pure
  re-export and stays until a router-owned cleanup removes it.
- **T6 both conflict outcomes are real** (additive store methods
  `resolveConflictUseServer`/`resolveConflictKeepMine`, engine-tested;
  `sync_service.dart` unchanged). Nothing is labelled beyond what the
  engine does.
- **T7 no app-version row:** the app has no package-info dependency,
  so no version is hardcoded or fabricated.
- **T8 pit kit deleted.** The router's only edit in the whole rebuild
  is `PitTokens` → `TorqueTokens` (import + 4 motion references,
  values aliased-identical). Pit-migration allowlist is empty and
  stays a guard; oversized allowlist holds only the four logic files.

## Rules per wave

- Delete only what the wave's replacement makes unreachable (import graph
  proof in the wave report, as in T0).
- Tests protecting replaced screens are deleted or re-pointed in the same
  wave (AUDIT flags the known-obsolete set).
- Goldens: regenerate only the rebuilt screens' shots; a red golden outside
  the wave's screens blocks the wave.
- Hygiene/parity allowlists only shrink; a wave that cannot lower its
  target count says why in its report.
