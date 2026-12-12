# Public report completion — evidence (2026-12-01)

> Follow-up fix (same day): video cards on the public page never opened
> anything — `report.js` had no handler for `data-action="open-video-dialog"`
> (only `open-part-dialog` was wired). Fixed by routing video cards through
> `openPartDialog` (click + keyboard) with a `data-caption` fallback for the
> caption. Headed proof: `tools/qa/pubvideo_check.py` — first video card
> click → dialog opens with the token-scoped `/video/` src, `readyState 4`,
> `error 0`, video box visible, 0 console errors, 0 failed requests;
> screenshot `screenshots/video-dialog-playing.png` shows the player with
> real frames + controls. Unit test asserts the `open-video-dialog` wiring
> is rendered. Full suite still 52/52 green after the change.
>
> Damage-map artwork (same day): the generic side-outline wireframe is
> replaced by the shared staff-app top-view map
> (`orientmobileapplication/.../assets/vehicle_maps`): `vehicle-map-base.png`
> (1254px raster) + `vehicle-map.json` (25 named parts) copied to
> `server/src/main/resources/public-report/` and served from `/r/assets/`.
> `ReportViewMapper.damageMapParts` loads the geometry once and colors ONLY
> what the snapshot proves — wheel regions from positional tyre measurements
> (FL/FR/RL/RR → good/attention/defect, with a link to the matching
> damage-zone panel when that exact item is a zone); all 21 other panels
> render neutral (no per-panel position data exists, and the map does not
> invent any). The stale `7 of 7` tag is now `Top-View Zones Mapped &
> Verified` (EN/ES). Headed proof: `tools/qa/pubmap_check.py` — base loads,
> 25 parts, live wheels green, 0 console errors, 0 failed requests;
> screenshot `screenshots/damage-map-topview.png`. Unit test asserts 25
> parts, wheel status, neutral panels, and absence of the old wireframe.

Live job: `JOB-C45B8CD7` (PUBLISHED, ACTIVE link, 6 categories / 30 items /
30 PUBLIC_FULL photos; videos present per item) at `/r/{token}` (token in
`tools/qa/pubreport_check.py`). No commits; no migrations; no API changes.

## Files changed
- `server/src/main/resources/templates/report/public-report.html`
  - Removed quick-nav `#documents` chip and the entire `<section id="documents">`
    (5 cards: Electrical, Battery, Pre/Post Test Drive, Tyre + hardcoded
    `14.2V`, `12.6V 680 CCA`, `100% Health`, `Cold Start · PASS`,
    `Dynamic Driving · PASS`, `5 checks completed` labels).
  - Hero grade now `${r.grade}` (snapshot `gradeCode` with pass-rate fallback),
    was hardcoded `A`.
  - Key findings use the item's real owning category (`withCategory` in the
    mapper), was hardcoded `brakingSystem` label.
  - Checklist rows, findings, zone and tyre cards carry `data-photos`
    (all-photos JSON) for the dialog.
  - Wireframe SVG pins neutralized: fake `data-zone-target` mapping and the
    hardcoded active damage pin removed; real zone buttons/panels drive.
  - Tyre cards: fabricated pressure/brake-pad matrix replaced by the honest
    measurement spec (hidden when empty); tread gauge hidden when empty;
    header tag is the real assembly count; empty state added.
  - Gallery/videos empty states added (`noPhotos` / new `noVideos` label);
    lightbox total renders the real showcase size (was hardcoded `38`);
    video duration pill and thumbnail render only when present (neutral
    placeholder otherwise).
  - Verification card now shows Finalized/Published dates (hash, report
    number and version were already present).
  - Item dialog gained an all-photos thumbnail strip (`#dialog-part-thumbs`);
    media boxes hide when the item has no photo/video (text-only fallback).
  - `<link rel="icon" href="data:,">` added: the page previously fired a
    `/favicon.ico` request that the API answers 401, the only console error.
- `server/src/main/resources/public-report/report.js`
  - `openPartDialog` parses `data-photos` (all photos, first-photo fallback),
    renders clickable thumbnails, swaps the main image, hides the photo/video
    boxes when absent. No `#documents` references (none existed).
- `server/src/main/resources/public-report/report.css`
  - Removed the Documents Center block; added thumbnail strip, video
    placeholder and wide-matrix styles.
- `server/src/main/java/com/truereport/reports/ReportViewMapper.java`
  (page model only)
  - Items expose `photoUrls`/`photoUrlsJson` (all photos) and per-item videos
    (`hasVideo`, `videoUrl`, `videoUrlsJson`, caption note-or-reason).
  - `videos()` reuses the per-item helper (same output as before).
  - `withCategory`: key findings resolve their owning category.
  - `grade` with snapshot-grade-first fallback (A 90+, B 80+, C 65+, D).
  - `tyreAssemblies(language)`: localized positions (`frontLeft`…), all
    photos + first video per assembly; `pressure`/`brakePad`/`diagnosticSensor`
    removed (were always empty).
  - `damageZones`: all photos + first video per zone.
  - `vehicleShowcase`: dedupes by derivative (fallback asset id), so the
    gallery shows every PUBLIC_FULL image exactly once.
- `server/src/main/java/com/truereport/reports/ReportMessages.java` +
  `report_en/es.properties`: removed the 6 document-only keys
  (`electricalReport`, `batteryReport`, `beforeTestDriveReport`,
  `afterTestDriveReport`, `tireReport`, `downloadAllDocuments` — verified
  unused elsewhere); added `noVideos` (+ ES translation).
- `server/src/test/java/com/truereport/reports/PublicReportCompletionTest.java`
  (new): renders `report/public-report` through the real mapper + real
  Thymeleaf template (mock web exchange for `@{...}` links).

Untouched: `print-report.html`, `ReportPdfService`, `ReportGenerationService`,
document pipeline, link semantics, PDF endpoint, migrations, seeds.

## Removed hardcoded docs/values
- Section, nav chip, all 5 cards, `14.2V`, `12.6V 680 CCA`, `100% Health`,
  `Cold Start · PASS`, `Dynamic Driving · PASS`, `4 Wheels · PASS`,
  `5 checks completed`, hardcoded grade `A`, hardcoded lightbox total `38`,
  hardcoded `brakingSystem` category on findings + tyres header, fabricated
  pressure/brake-pad cells, fake wireframe zone mapping + active damage pin.
- Remaining "Cold Start" text on live pages is the real checklist item
  `ROA-STR-01` label with its real category — snapshot content, not fake.

## How all photos per item are exposed
`items()` collects every image derivative of the item into `photoUrls` and a
pre-serialized `photoUrlsJson`; the template writes it as `data-photos` on
finding cards, checklist rows, zone buttons and tyre cards; `report.js`
`openPartDialog` parses it, shows the first as the main image and renders all
as thumbnails (click swaps + re-targets the lightbox). Single-photo items
behave exactly as before (strip hidden when < 2).

## Counts (live JOB-C45B8CD7, `counts.json`)
- categories 6 / items 30 rendered; gallery cards 30, all `naturalWidth > 0`,
  all `/photo/` token-scoped; videos 30 token-scoped `/video/` cards.
- Key findings 0 (clean job) — empty-state card renders.
- Dialog: synthetic trigger with 2 REAL gallery URLs → 2 thumbs, thumb swap
  verified, screenshot saved.

## Tests + results
- `PublicReportCompletionTest` (2 tests): full model + rendered-HTML asserts
  (no documents/banned values; 2-photo item exposes both URLs; category/grade/
  dates/buttons render; empty-evidence page shows honest empty states). PASS.
- Full `mvn test`: **52 tests, 0 failures, BUILD SUCCESS** (`test-output.txt`).
- Playwright headed Chromium (`tools/qa/pubreport_check.py`): 1440 + 390
  screenshots, dialog screenshot, HAR, console log — **0 console errors,
  0 failed requests** (`har/public-report.har`, `console/public-report.log`).
- PDF gating: this ACTIVE link has `pdfDownloadEnabled=false` → no buttons,
  `/pdf` → 404 (flag respected). Button rendering with the flag on is
  asserted in the render test; PDF bytes covered by release-gate smoke.

## Gaps (snapshot genuinely lacks them)
- No live job has an item with 2+ photos (harness captures 1/item), so the
  multi-photo dialog was proven with 2 real gallery images via a synthetic
  trigger + the 2-photo unit-test item — noted in `counts.json`
  (`synthetic_trigger_photos`, `thumb_swap_ok`).
- Damage zones derive only from non-clean body/paint/exterior/tyre/brake
  items (clean job → zone buttons render from snapshot; SVG is a neutral
  illustration with no fake status).
- Videos on this job reuse item photos as thumbnails (mapper fallback);
  a video without any item photo shows the neutral placeholder.
