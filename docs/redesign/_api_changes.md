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

## Templates · Usage info + status filter (TPL3-02, server only)

Additive only on `GET /api/v1/platform/master/templates` (list) and its
`/{id}` detail:

- `status` now accepts the canonical union of both template axes
  (`TemplateStatuses.ALL`): template status `DRAFT`/`ACTIVE`/`RETIRED` and
  version status `DRAFT`/`PENDING_APPROVAL`/`PUBLISHED`/`RETIRED`. A row
  matches when its template status OR any of its versions has the value
  (`DRAFT`/`RETIRED` exist on both axes and match either).
  `status=PENDING_APPROVAL` keeps its exact previous meaning (version axis
  only, newest submission first), so existing clients are unchanged. An
  unknown value is 400 `INVALID_STATUS_FILTER` listing the allowed set.
- Every template row (list and detail) gains `usage`:
  `{jobCount, activeJobCount, lastUsedAt, inUse}` - jobs pinned to any
  version of the template, of which the in-flight ones (open statuses,
  `inUse`), and the latest job creation time (ISO local, null when never
  used). One aggregate query per list page (no N+1); detail runs the same
  aggregate once.

Retirement is not blocked by usage - no retire-in-use guard exists; after
retirement new jobs are already blocked by `TemplateAvailability`. The
platform app reads known JSON keys only, so no client change is required; a
usage badge is a follow-up (the frozen key `dashboardWorkshopsJobs`
"Jobs: {count}" can label the count, a "last used" label needs a new key at
the next ARB re-freeze). Rollback: drop the `usage` field and restore the
single-value status filter.

**done 0 · blocked 0**
