# J7a — Summary Gate

## Scope
Rebuilt `/jobs/:id/summary` as the Pit Lane sign-off gate (`SummaryView` + `TechnicianSummaryPage`), keeping `review_ui.dart`, `signature_screen.dart`, and `technician_completed_page.dart` untouched:

- **Score Hero**: `PitCard` with `Draft score` eyebrow, `56/64 w800` tabular score, `22/28 w800` server-owned grade (or `Not graded` when null), `Safety cap applied` warning `PitPill`, and single `PitMiniProgress` (`{done} of {total} items`).
- **Blockers & Warnings**: Ordered item blockers first (deep-linking to `/jobs/:id/items/:itemCode`), then sync blockers (`/sync`), then signature (`/jobs/:id/signature`). Each 64px `PitRow` shows icon, 2-line title, item label/code subtitle, and `Fix` + chevron. Warnings render quietly below; raw blocker codes are never shown.
- **Conflicts**: `PitNote` warning (`Sync conflict on {count} item`) with `Resolve conflict` action to `/sync`; removed unused `clean_conflict_panel.dart`.
- **Receipt & Completion**: `PitList` of `PitKeyValue` rows (`Job reference`, `Vehicle`, `Plate`, `Items`, `Draft score`, `Grade`). Completion uses a fresh `clientRevision: DateTime.now().millisecondsSinceEpoch` at tap time, idempotency key, loading spinner + double-tap guard, server-blocked `PitNote` danger banner, and navigates to `/jobs/:id/completed`. Read-only mode shows `Back` only.

## Evidence Screenshots
- `docs/redesign/v2/evidence/J7a/summary_390_blockers.png`
- `docs/redesign/v2/evidence/J7a/summary_390_ready.png`
- `docs/redesign/v2/evidence/J7a/summary_390_conflicts.png`
- `docs/redesign/v2/evidence/J7a/summary_390_readonly.png`
- `docs/redesign/v2/evidence/J7a/summary_390_offline.png`
- `docs/redesign/v2/evidence/J7a/summary_390_rtl.png`
- `docs/redesign/v2/evidence/J7a/summary_390_200.png`
- `docs/redesign/v2/evidence/J7a/summary_1440.png`
