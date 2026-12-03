# Public report — modern redesign

**Target:** `server/src/main/resources/templates/report/public-report.html` (Thymeleaf), 
`server/src/main/resources/public-report/report.css`, `report.js`
**Mode:** redesign from scratch (structure and styles replaced), then a visual pivot to a modern product UI after review.
**Date:** 2026-12-03

## Direction

- **Archetype:** docs shell — sticky masthead, contents index, numbered chapters, card-based evidence.
- **Signature move:** one large **86%** score numeral in Plus Jakarta Sans, sitting in a white verdict card with four tinted count tiles; the page has no other display-scale number.
- **Surface language:** white cards (`16px`), cool neutral canvas, emerald accent, soft borders and shadows; controls `14px`, chips `999px`, dialogs `20px`, mobile sheets `24px`. No serif, no paper texture, no editorial rules.
- **Width:** the web report is **90% of the viewport**, centred with 5% side margins and no extra side gutter; prose is still capped at 62–68ch. The PDF keeps the full A4 content width.
- **Theme:** light is the default even when the OS is dark. A moon/sun control in the masthead switches to dark, updates the browser theme colour, and persists the choice in `localStorage`. The preference is applied before paint by a small head bootstrap.
- **Hierarchy:** “Overall condition” labels the score, “Final decision” labels the verdict, a workshop/date byline sits under the vehicle name, the contents index is titled, and the sticky masthead shows the current chapter.
- **Category clarity:** every checklist category is a card with a tinted header, a status-coloured left edge, its score/count, and its own item list below a divider. Items cannot be confused with the category header.
- **Colour as meaning:** emerald = score, grade, links and healthy metrics; amber = attention; red = defect; mint tiles = verification count. Labels stay muted so values win.

- **PDF:** every Download PDF button first asks for a language in the same dialog style, then requests `/r/{token}/pdf?lang=<code>`. The server renders the **same public report page** to A4 with the same cards, score tiles, category cards, status colours and typography; inline styles, embedded fonts, photos, map and signature; interactive controls are hidden in print. Print packing is compact: a 4-column evidence grid, 3-column video cards, and each category + its checklist items kept together on one page. The selected language changes the PDF chrome and dates; the inspection content stays in the language the report was issued in, and the PDF/dialog show that note. The download is named `inspection-report-<lang>.pdf`.

## What changed structurally

Before: sticky emerald header, chip nav, 2-column vehicle/score hero, condition stat cards, flat category accordions, masonry gallery, card grid for tyres/videos, light-only palette.

After: full-width masthead with theme switch → vehicle cover with byline → single white verdict card with tinted counters → titled contents card → numbered chapters (Overview, Key findings, Findings by category, Exterior map, Tyres, Evidence photos, Videos, Audit & verification) → appendix for uncompleted checks. The checklist categories are now contained cards instead of bare accordion rows.

## Kill list

- Removed the entire old stylesheet (≈4,715 lines) including: `.report-header`, `.header-inner`, `.quick-nav-bar`, `.nav-chip`, `.hero-grid`, `.hero-vehicle-card`, `.hero-score-card`, `.score-ring-*`, `.odometer-details-section`, `.condition-stat-card`, `.category-accordion`, `.check-row-item`, `.gallery-masonry-*`, `.tyre-modern-card`, `.video-card`, `.mobile-dock*`, `.part-detail-dialog` internals, `.lightbox-*`, `.verification-*`.
- Removed the editorial serif stack, warm paper canvas, oversized serif numerals, hairline “certificate” band, and the contents-as-rules treatment after review.
- Removed `@import url("tokens.g.css")` from the page stylesheet. `tokens.g.css` stays on disk because the print/design-system tooling still reads it.
- Rewrote `report.js` (old ≈766 lines): removed global `currentPart*`/`currentGallery*` variables, per-element listeners, duplicated click + keydown handlers, dead `.visual-filter-bar` / `.score-cat-bar-item` code, the count-up timer, the scroll-shadow header listener, inline `style.display` filtering, and the old smooth-scroll handler.
- Public PDF downloads no longer serve the legacy pre-generated artifact or the old `print-report.html` layout. They render the public page on demand so the PDF matches the current UI and the chosen language. The legacy artifact generation remains untouched for other internal consumers.
- Removed the old duplicated `</main>` in the template.
- Dropped the old score ring, shimmer sweep, and decorative card animations; the score is now static and readable.

## Files

Replaced:
- `server/src/main/resources/templates/report/public-report.html`
- `server/src/main/resources/public-report/report.css` (old 4,715 lines → new 1,813)
- `server/src/main/resources/public-report/report.js` (old 766 lines → new 702)

Created:
- `docs/evidence/public-report-modern-2026-12-03/` (this folder)

Updated:
- `ReportPdfService.java`, `ReportFonts.java`, `PublicReportService.java`, `api/PublicReportController.java`: same-page PDF rendering, embedded public fonts/photos, language-aware `/pdf?lang=`.
- `ReportMessages.java` + `i18n/report_{en,ar,es,fr}.properties`: `copied`, `shareCopied`, `copyFailed`, `previousPhoto`, `nextPhoto`, `contents`, `switchToDark`, `switchToLight`.
- `templates/report/unavailable.html`, `temporarily-unavailable.html`: semantic shell, light default theme, same CSS.
- `PublicReportPreviewDumpTest.java`: render harness, now skipped unless `-Dpreview.out=...` is supplied.
- `PublicReportPdfRenderTest.java`: proves the PDF uses the same page, embeds assets, removes scripts, and switches chrome to Arabic.

## Gates

- **Axe (light):** 0 violations.
- **Axe (dark):** 0 violations (tested by clicking the theme switch, not by emulating media).
- **Widths:** 320 / 360 / 390 / 744 / 1024 / 1440 — `scrollWidth === clientWidth` at every width, no clipped content.
- **Console:** 0 errors / 0 page errors at every width.
- **Keyboard + interaction:** 31/31 automated checks — skip link first, Enter opens the finding dialog, focus enters the dialog, Esc closes it and returns focus, arrow keys browse the lightbox, scoring dialog closes, defect filter shows only defects, gallery filter, zone switch, clipboard copy, share fallback, OS-dark does not override the light default, theme toggle/persistence, 320px reflow.
- **Unit tests:** `PublicReportCompletionTest`, `ReportLanguageCatalogTest`, `PublicBaseUrlGuardTest`, `PublicReportPdfRenderTest` pass.
- **PDF:** the language dialog offers the registry languages; selecting Arabic issues `/r/preview-token/pdf?lang=ar`; the Java-rendered PDF HTML passes the same-page/embedded-asset/Arabic-chrome tests and prints to A4.
- **Diff:** `git diff --stat` for the report surface: 2,737 insertions / 5,479 deletions. Deletions dominate.
- **Repo gate:** `npm run gate` remains red on pre-existing Flutter localisation/status-array findings outside this change; no new report files appear in its output.

## Deliberately dropped

- The old two-column vehicle/score hero and its SVG score ring.
- The chip navigation bar; the contents card and sticky chapter label replace it.
- Auto system-dark; light is the explicit default with a persistent switch.
- Decorative serif/italic display type, warm paper tones, and editorial rules.
- The unused tokens import from the page stylesheet (file retained for print tooling).

## Screenshots

Preview fixture uses generated placeholder vehicle-photo plates (`/r/{token}/photo/*` served locally); real reports use the stored evidence derivatives.

- `before/before_1440_top.png`, `before/before_1440_full.png`, `before/before_390_full.png` — the page as it was before this rebuild.
- `after/after_1440_top.png`, `after_1440_full.png`, `after_390_top.png`, `after_390_full.png`, `after_320_top.png`, `after_744_top.png`, `after_1024_top.png`.
- `after/after_1440_dark.png` — dark mode.
- `after/after_1440_dialog.png`, `after_1440_lightbox.png`, `after_1440_scoring.png` — dialogs.
- `after/after_sec_*` — each chapter at 1440 and 390.
- `after-ar/after_1440_ar.png`, `after_390_ar.png` — RTL chrome.
- `pdf/language-dialog.png` — the language prompt shown before download.
- `pdf/public-report-en.pdf`, `pdf/public-report-ar.pdf` — the rendered PDFs (6 A4 pages each for the fixture).
- `pdf/pdf-en-page1.png`, `pdf/pdf-ar-page1.png`, `pdf/pdf-en-page2.png` … — PDF pages.
- `audit/audit.json`, `audit/screenshots.json` — raw gate output.
