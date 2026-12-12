# Batch 3 report — UX + API polish (QB-1/2/3/8, QC-3, QD-3/4/6)

## QB-1 — branded cold boot
`tools/qa/rem_b3_splash.py` inserts a branded splash (`#app-splash`, TR mark,
app name, loading bar) into the three `web/index.html` shells. It hides on
`flutter-first-frame` with a 10s failsafe. No Flutter code change; release
cold-start timing to be measured in the release profile.

## QB-2 — post-login landing
`platform_login_page.dart` now `context.go('/dashboard')` after a fresh
sign-in, matching the signed-in `/signin → /dashboard` guard. Per-destination
deep links still work — only the post-login hop is pinned.

## QB-3 — retire by code alias (D6 additive)
`PlatformOptionSetService.retireValue` resolves the `{valueId}` segment by ID
first, then by code (trimmed, upper-cased) within the set. ID endpoints kept;
unknown identifiers still 404. Tests: `OptionSetRetireAliasTest` 3/3
(by-code case-insensitive, by-ID kept, unknown 404).

## QB-8 — bulk-approve copy
`bulkApproveCountLabel` uses the additive `bulkApproveCount[Ui]WithSkipped`
keys (`{eligible} eligible, {skipped} safety-critical skipped`, EN/ES/FR
bundles) when `skipped > 0` and the bundle carries them; otherwise falls back
to the legacy `bulkApproveCount[Ui]` copy. Tests: `bulk_approve_label_test`
3/3 (with-skipped, zero-skipped fallback, predated-bundle fallback).

## QC-3 — PATCH partial update (D6 additive)
`PATCH /workshop/jobs/{id}` with `PatchJobRequest` (every field optional;
absent keeps the stored value). Absent `version` skips the optimistic-lock
check; a provided `version` must match or the call fails 409. `PUT` keeps its
full-replace contract. Tests: `PatchJobRequestTest` 4/4 (partial, single
field, version optional, route mapping).

## QD-3/QD-6 — quiet vehicle-photo empty state
`SummaryDto.hasVehiclePhoto` (additive) is true only with a `READY` photo row.
`vehiclePhotoProvider` returns null without firing a request when false (the
`404 → null` mapping stays as the delete-race fallback); the content provider
returns `[]` on 404 instead of logging. Tests: `Summary.hasVehiclePhoto`
parse/default in `server_conflict_test` 8/8 group; router-level quiet verified
live (photo-less job metadata 404, no request fired when flag false).

## QD-4 — conflict-detail endpoint (additive)
`GET /technician/jobs/{id}/sync/conflicts` (list) and
`GET /technician/jobs/{id}/sync/conflicts/{itemCode}` (item, 404 when absent).
The local outbox stays authoritative offline; the conflict screen adds a
`server: OPEN · rev N` note only when the call succeeds. Client:
`ServerConflict` + `serverConflictsProvider` (empty on any failure).
Tests: `ConflictDetailDtoTest` 3/3 (record, list+item routes, signatures);
`ServerConflict.fromJson` 2/2.

## QB-6 — unknown-route 404s
All three routers have `errorBuilder` 404 pages with a way home (technician
→ `/jobs`, workshop → `/workshop`, platform → `/dashboard`). Workshop guard
now uses `uri.path` and lets unknown paths fall through instead of swallowing
them at `/workshop`. Tests: `router_404_test` (technician), 
`admin_router_404_test` (workshop), `platform_router_404_test` (platform).

## Verification summary
- `mvn test`: **50/50 BUILD SUCCESS** (40 Batch 1–2 + 10 Batch 3).
- Technician `flutter test`: **234/234** (incl. 8 new server-conflict/guard +
  1 router-404; 4 shift goldens refreshed for the intentional `GST` suffix).
- Workshop `flutter test`: **9/9** (incl. 1 router-404).
- Platform `flutter test`: **4/4** (3 bulk-copy + 1 router-404).
- `flutter analyze` (3 apps): clean.
- Manual acceptance (live :8090, Batch 3 build): see `acceptance.json`.
