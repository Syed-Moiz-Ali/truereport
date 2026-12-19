# API changes — Inspection · Fieldwork

**None.** The redesign reads and writes only through the existing technician
endpoints (see `packages/api_client/lib/src/api_endpoints.dart`):

- `GET  /api/v1/technician/jobs/{jobId}/checklist` — job, categories, items, assessments, served result options
- `GET  /api/v1/technician/jobs/{jobId}/items/{itemCode}` — one item
- `POST /api/v1/technician/jobs/{jobId}/sync` — queued assessment mutations (result, issue values, measurements, notes)
- `POST /api/v1/technician/jobs/{jobId}/items/{itemCode}/evidence/init`
- `PUT  /api/v1/technician/jobs/{jobId}/items/{itemCode}/evidence/{evidenceId}/content`
- `POST /api/v1/technician/jobs/{jobId}/items/{itemCode}/evidence/{evidenceId}/complete`
- `GET  /api/v1/technician/jobs/{jobId}/items/{itemCode}/evidence`
- existing vehicle-photo init/content/complete endpoints
- existing `enumsProvider('result')` / `enumsProvider('evidence-type')` for labels and tones

No field was added, removed or re-shaped. No client DTO, mapper, repository or
OpenAPI change. No migration or rollback note is required.

## Review module (summary · signature · completed)

**None.** The review screens reuse the existing `technicianSummaryProvider`,
`technicianReviewProvider`, `technicianJobSummaryProvider`,
`technicianConflictsProvider`, `submitSignature` and `completeJob` calls
unchanged. No new field, endpoint or shape.

## Templates · master items (TPL1-01, server only)

Additive only: `PublishedItemDto` (served by `GET /api/v1/workshop/master/items`
and the published-item read) gains `organisationId` (UUID string, `null` for
platform-global content, otherwise the owning organisation). It lets the
template inclusion rule tell global from tenant-owned item versions; no
existing field changed meaning, no request or endpoint changed. The workshop
app's `PublishedItem.fromJson` reads known keys only, so no client change is
required. Rollback: drop the field (readers ignore it).

## Templates · Clone provenance (TPL2-02, server only)

Additive only: `POST /api/v1/org/templates/{id}/clone` (new; ORG_OWNER/ORG_ADMIN
through `ORG_TEMPLATES`, clones a visible template into the caller's own
ORGANISATION scope) and the existing
`POST /api/v1/workshop/templates/{id}/clone` now also accepts ORGANISATION
sources for a branch caller. `TemplateDetailDto` gains `sourceTemplateId`
(UUID, null when not cloned), `sourceTemplateVersionId` (UUID, null when the
source had no version) and `clonedAt` (ISO timestamp string, null when not
cloned). No existing field changed meaning; old clients read known keys only.
Rollback: drop the three nullable columns (`V197`) and the org clone route.

## Jobs · Sync · Profile · Shell · Sign-in

**None.** These surfaces read the existing `technicianJobPageProvider`,
`syncQueueStatusProvider`, `pendingOperationsProvider`,
`allTechnicianConflictsProvider`, `authControllerProvider`,
`supportedLocalesProvider` and the existing sign-in `AuthController` calls.
The only new reads are presentation-adjacent state that already exists
(`connectivityProvider` for offline chrome, `languageSelectionProvider` for the
current language name, `authControllerProvider` for the sync top-bar name).
No request/response shape, DTO, mapper, repository, OpenAPI or route changed.

**done 0 · blocked 0**
