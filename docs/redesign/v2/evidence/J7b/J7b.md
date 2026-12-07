# J7b — Signature & Completed Handover

## Scope
Rebuilt `/jobs/:id/signature` and `/jobs/:id/completed` in Pit Lane and deleted the unused Fieldwork review components (`review_ui.dart`, `signature_ui.dart`, `completed_ui.dart`, `fieldwork_item.dart`):

- **Signature (`SignatureView` + `TechnicianSignaturePage` + `SignaturePad`)**:
  - `PitTopBar` (56px, back 48px, `"Signature"`, `"{vehicle} · {plate}"`).
  - Centered max 620 `PitCard` with `"Customer signature"`, `"Sign inside the box."`, prefilled `PitField` signer name (`maxLength: 80`, helper `"The person handing over the car."`, inline blur/submit error), `SignaturePad` (240–280px, 14px radius, 1px border, Undo/Clear 44px targets), required helper `"Type the name and sign to save."` when disabled, `"Save signature"` (56px) + `"Back to summary"` (48px), danger `PitNote` on error, and read-only signed card without pad.
  - Preserves `submitSignature` payload, SHA-256 fingerprint, `DeviceIdentity.deviceId()`, idempotency key, and pop + provider invalidation on success.
- **Completed (`CompletedView` + `TechnicianCompletedPage`)**:
  - Centered max 520 column with 96px reduced-motion-aware success mark, `"Inspection complete"`, `"Sent for review."`, server status `PitPill` (hidden when missing from `statusesProvider('job')`, never inventing `PENDING_REVIEW`), 6-row `PitKeyValue` receipt (`Job reference`, `Vehicle`, `Plate`, `Items`, `Draft score`, `Grade` with `—`/`Not graded` for nulls), and `"Back to jobs"` (`context.go('/jobs')`).
  - Loading `PitSkeleton` and `PitError` with Retry + Back (no success mark on error).

## Evidence Screenshots
- `docs/redesign/v2/evidence/J7b/signature_390_empty.png`
- `docs/redesign/v2/evidence/J7b/signature_390_drawing.png`
- `docs/redesign/v2/evidence/J7b/signature_390_signed.png`
- `docs/redesign/v2/evidence/J7b/signature_390_readonly.png`
- `docs/redesign/v2/evidence/J7b/signature_390_rtl.png`
- `docs/redesign/v2/evidence/J7b/signature_390_200.png`
- `docs/redesign/v2/evidence/J7b/signature_1440.png`
- `docs/redesign/v2/evidence/J7b/completed_390.png`
- `docs/redesign/v2/evidence/J7b/completed_390_rtl.png`
- `docs/redesign/v2/evidence/J7b/completed_390_200.png`
- `docs/redesign/v2/evidence/J7b/completed_1440.png`
- `docs/redesign/v2/evidence/J7b/completed_390_loading.png`
- `docs/redesign/v2/evidence/J7b/completed_390_error.png`
