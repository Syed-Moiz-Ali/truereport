# J6b — Photo Markup, Evidence Viewer & Mark Prompt

## Scope
Rebuilt `photo_markup_page.dart` (the one documented dark surface using `FieldworkDark`), rebuilt `fieldwork_evidence_viewer.dart` as a light `PitDecisionSheet` for video and documents, and updated `ItemMarkPrompt` (`item_sheet_view.dart` + `assessment_screen.dart`).

## What Changed
- **Photo markup** (`photo_markup_page.dart`):
  - Kept `FieldworkDark` palette (`canvas`, `bar`, `stroke`, `text`, `textMuted`, `textDisabled`, `fill`, `fillStrong`) with zero raw hex colors.
  - 56px top bar with 48px back/close, item/photo title (16 w700, 1–2 lines), and 48px Undo/Clear buttons disabled when `!_hasMark`.
  - Centered LTR canvas (`maxWidth: 960` on 1440), dark loading placeholder, and decode error state with Retry/Close.
  - Opaque dark bottom dock (`maxWidth: 720` on 1440): `Circle` & `Pen` 48px tool chips, 3 colour swatches (Red, Amber, White) 44px targets with semantics + ring + check, `Cancel` 48px, and `Save mark` 56px primary (disabled when no stroke, inline spinner while saving, returns `MarkedPhoto`).
- **Evidence viewer** (`fieldwork_evidence_viewer.dart`):
  - Light `PitDecisionSheet` (`wrapContent: true`, `24` radius, scrim, 48px close) with eyebrow `"Evidence"` and title `"Video"` / `"Document"`.
  - Video: 16:9 / video-aspect player with `VideoPlayerController`, Play/Pause 48px control + semantics, position/duration, byte size, and error+retry `PitNote`. Reduced motion never autoplays.
  - Document: icon, uppercase MIME subtype + size, and `"Attached document"`.
  - Footer: `Close` tonal button and optional danger-text `Delete evidence` action.
- **Mark prompt** (`item_sheet_view.dart`, `assessment_screen.dart`):
  - `PitCard` row with photo icon, `"Mark the photo"` + `"Draw on the photo to show the defect"`, and `"Mark photo"` action (`DEFECT_FOUND` + photo exists). Transitions to `"Marked"` + `"Re-mark"` after markup returns.

## Verification
- `flutter analyze`: `No issues found!`
- `flutter test`: full suite green
- `flutter test test\inspection\photo_markup_shots_test.dart`: `9` goldens passed without `--update-goldens`
