# J6a / J6a.1 — Source-Only Evidence Capture + Item Evidence Strip

## Scope
Made `EvidenceCaptureSheet` source-only (no caption, no poster), reduced `EvidenceCaptureRequest` to `{ source }`, wired `assessment_screen.dart` (`_captureEvidence`) so tapping `Add photo` / `Add video` / `Add document` opens the sheet before invoking `EvidenceCaptureService`, and kept `DOCUMENT` support and two-line missing-evidence summaries intact.

## What Changed
- **Source-only capture sheet** (`evidence_capture_sheet.dart`):
  - Removed caption `PitField`, `captionEn`, poster checkbox row, and `capturePoster`.
  - `EvidenceCaptureRequest` now carries only `final EvidenceSource source` (default `EvidenceSource.camera`).
  - Body shows only the type hint (`technicianPhotoGuide`, `technicianVideoWindow`, `technicianDocumentGuide`).
  - Footer: `Take photo` / `Record video` (`EvidenceSource.camera`) + `Choose from gallery` (`EvidenceSource.file`) for `PHOTO`/`VIDEO`, `Choose file` (`EvidenceSource.file`) for `DOCUMENT`, and `Cancel` (`null`).
- **Wired into item sheet** (`assessment_screen.dart`):
  - Replaced `_captureDirect` with `_captureEvidence(type, evidenceTypes)` on `onCapturePhoto`, `onCaptureVideo`, and `onCaptureDocument` (`requirement.requiresDocument`).
  - `showEvidenceCaptureSheet` opens first; cancelling returns `null` without calling `EvidenceCaptureService`; selecting a source calls `capturePhoto(source: ...)`, `recordVideo(source: ..., existingSha256: ...)`, or `pickDocument()`.
- **Strip & L10n** (`item_sheet_view.dart`, `en.json`, `ar.json`, `technician_keys.dart`, `COPY.md`):
  - Document tiles render `Icons.description_outlined` + uppercase MIME subtype (`PDF`) without caption.
  - Added `technicianEvidenceTakePhoto` and `technicianEvidenceRecordVideo` (EN + AR).

## Verification
- `flutter analyze`: `No issues found!`
- `flutter test`: full suite green
- `flutter test test\inspection\evidence_capture_shots_test.dart`: `10` goldens passed without `--update-goldens` (including `item_sheet_capture_390.png`)
