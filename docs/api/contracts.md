# API contracts — TrueReport

Additive changes only. No existing field is repurposed; new behavior is
backward compatible unless the ledger records an explicit decision.

## Quirk index (carried references)

| # | Quirk | Status |
|---|---|---|
| 3 | Naive timestamps mean Dubai wall time | **Superseded by the timezone contract below** — naive input is still accepted as Dubai wall (no-offset assumption), but every emission now carries `Z`. |

## Timezone contract (remediation QA-A1, Batch 1)

All timestamps the API accepts or emits are UTC instants rendered as
ISO-8601 **with an explicit zone** (`2026-11-18T10:00:00Z`). Bare wall clocks
without a zone designator are never emitted.

### Client → server (input)

| Input shape | Meaning | Stored |
|---|---|---|
| `2026-12-15T10:00:00Z` (or any `±HH:MM` offset) | Real instant | Same instant, UTC |
| `2026-12-15T14:00:00` (no offset) | Dubai wall time (Asia/Dubai, UTC+4, no DST) — the documented no-offset assumption | Instant minus 4h, UTC |
| blank / absent | No schedule | `null` |

Server implementation: `InstantTimes.parseStoredUtc` (`shared.time`).
Create/update paths that accept a schedule: `POST/PUT /workshop/jobs`,
legacy `POST /workshop/legacy/jobs`.

### Server → client (output)

Every timestamp field (`scheduledAt`, `startedAt`, `completedAt`,
`approvedAt`, `publishedAt`, `cancelledAt`, `createdAt`, `updatedAt`,
`activatedAt`, `revokedAt`, `generatedAt`, `occurredAt`, `readAt`,
`finalizedAt`, `publishedAt`) is formatted with `InstantTimes.formatUtc`
→ `...Z`. Same instant as before; only the designator is new.

Date-only filters (`from`/`to`) mean "that day in Dubai" and are converted
to UTC bounds server-side (`InstantTimes.dubaiDayBoundUtc`).

### Backfill

Migration `V142__scheduled_at_utc_backfill.sql` shifts pre-existing
`platform_jobs.scheduled_at` rows (stored Dubai wall) by −4h to UTC.
Audit: 3 rows, all `2026-12-15 14:00`, uniform convention. Rollback and
verification query are documented in the migration header.

### Not in scope (unchanged)

Evidence `capturedAt` timestamps keep the device-wall-clock convention
(`WallClockTimes`) and are not Z-suffixed.

## Batch 2 additive changes (remediation, backwards compatible)

- `JobDto.warnings: string[]` (may be absent on old payloads; clients treat
  missing as `[]`). Currently emits `DUPLICATE_VIN` when another job in the
  same workshop carries the same VIN. Repeats are allowed (D2).
- New error codes (existing envelopes/shapes unchanged):
  `EVIDENCE_CONTENT_REJECTED` (422, upload bytes fail sniffing),
  `SIGNATURE_INVALID` sub-causes `NAME_TOO_SHORT`, `MIME_NOT_ALLOWED`,
  `PAYLOAD_TOO_LARGE`, `IMAGE_INVALID` (422),
  `INVALID_PAGINATION` (400 when `page < 0` or `size` outside `1..100`),
  `WORKSHOP_EMAIL_EXISTS` (409 on duplicate contact email, D3).

### Consumers

- Workshop admin: wizard sends UTC (`scheduledAtIso` → `toIso8601String`);
  scheduled times render with an explicit zone label
  (`WorkshopClock.formatInstantWithZone`, `dashboardSchedule`, report sheet).
- Technician: `parseWallTime` converts both forms to Dubai wall;
  slot labels carry an explicit `GST` suffix.
- Public report/PDF: `formatDate` parses offset-aware values and renders
  `dd MMM yyyy, HH:mm GST`.

## Batch 3 additive changes (remediation, backwards compatible)

- `PATCH /workshop/jobs/{id}` (QC-3, D6): partial customer/vehicle update.
  Every field optional; absent keeps the stored value. Absent `version`
  skips the optimistic-lock check; a provided `version` must match or the
  call fails `409 VERSION_CONFLICT`. `PUT` keeps its full-replace contract.
- `SummaryDto.hasVehiclePhoto: boolean` (QD-3/QD-6): `true` only when a
  `READY` vehicle photo row exists. Technician gates both the metadata and
  content fetches on it, so jobs without a photo never fire a 404; the
  `404 → null/[]` mapping stays as the delete-race fallback.
- `GET /technician/jobs/{id}/sync/conflicts` and
  `GET /technician/jobs/{id}/sync/conflicts/{itemCode}` (QD-4): server-side
  open conflicts (`itemCode, clientRevision, serverRevision, state,
  createdAt`). The local outbox stays authoritative offline; the screen only
  adds a "server: OPEN · rev N" note when the call succeeds.
- Option-set value retire accepts ID **or** code (QB-3, D6):
  `POST /platform/master/option-sets/{id}/values/{valueIdOrCode}/retire`
  resolves by ID first, then by code within the set. ID endpoints kept.
- `platform_admin` bulk copy (QB-8):
  `page.translationReview.bulkApproveCount[Ui]WithSkipped`
  (`{eligible} eligible, {skipped} safety-critical skipped`); the client
  falls back to the legacy `bulkApproveCount[Ui]` copy when the bundle
  predates the keys.

## Batch 4 additive changes (M1-12 snapshot pin guarantees, backwards compatible)

- The job checklist snapshot is pinned in the same transaction as job
  creation (admin, technician and the offline-replay create). The existing
  `PinnedDto.snapshotHash` is the pin identity a client sends back.
- `SyncMutation.snapshotHash` (optional): the pin hash the op was produced
  against. When present and different from the job's pin, the op is not
  applied - it is returned in `SyncResult.conflicts[]` and recorded as an
  open sync conflict. Older clients omit it and keep the previous behaviour.
- `EvidenceInitRequest.snapshotHash` (optional): same check for offline
  evidence replay; a mismatch is `409 SNAPSHOT_PIN_CONFLICT` and the op stays
  queued locally.
- New error code `SNAPSHOT_PIN_CONFLICT` (409, message key
  `error.technician.snapshotPinConflict`): the stored pin does not verify
  (content hash, template version or readability). Live configuration is
  never served in its place; an administrator must resolve it. Legacy jobs
  without a pin are repaired on first read instead.
