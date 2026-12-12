# J6c — Vehicle Cover Photo

## Scope
Rebuilt the vehicle cover photo flow in Pit Lane while keeping the existing vehicle-photo API, upload flow, providers, and invalidations untouched:

- **Gate (`VehiclePhotoGate`)**: Single primary `"Add photo"` button (`56px`, `expand: true`) opening the source-only `showEvidenceCaptureSheet(..., evidenceType: 'PHOTO')`. Captures and uploads only after the technician picks Camera or Gallery (`EvidenceSource.camera` / `EvidenceSource.file`). Keeps `"Continue without photo"` (`48px`), `PitProgress` (`6px` + `"Uploading vehicle photo"`), and danger `PitNote` + `"Retry upload"` (`48px`).
- **Missing Banner (`VehiclePhotoBanner`)**: `PitNote(tone: PitTone.warning)` with `Icons.add_a_photo_outlined`, `"Vehicle photo missing"`, and a tonal `"Add photo"` action when editable (`onAdd != null`; hidden in read-only mode).
- **Header Thumbnail (`VehiclePhotoThumb`)**: 44x44 rounded `Image.memory` thumbnail with `1px` `pit.colors.border`, car-camera placeholder while empty/loading, `Semantics(button: true, label: vehiclePhotoRetake)`, `Tooltip`, and retake badge.
- **Board Wiring (`TechnicianJobBoardPage`)**: Passes served `enumsProvider('evidence-type')` records to `VehiclePhotoGate`, hides banner Add action in `readOnly`, and opens the gate directly on thumb retake (replacing via `initVehiclePhoto` without deleting first).

## Evidence Screenshots
- `docs/redesign/v2/evidence/J6c/vehicle_photo_gate_390.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_gate_390_rtl.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_gate_390_200.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_gate_1440.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_sheet_390.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_banner_390.png`
- `docs/redesign/v2/evidence/J6c/vehicle_photo_thumb_390.png`
