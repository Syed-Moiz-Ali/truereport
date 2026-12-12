# UI-RESULTS — per screen, viewports, states (Q3)

Evidence: evidence/Q3/*.png (+ FULLFLOW ui_*.png referenced where reused). Method: Playwright hard navigations (deep-link + full reload per route), mouse-coordinate interaction (Flutter web has no stable DOM selectors for most controls).

## Coverage

| App | Routes captured (1440×900) | Routes captured (390×844 / 1024) | States |
|---|---|---|---|
| Platform | dashboard (loading+loaded), workshops, workshops/new (FULLFLOW), workshop record (FULLFLOW), items, item edit (FULLFLOW), reports (doc types), audit-log, profile, translations deep-link | dashboard, workshops, items | loading skeleton (dashboard, workshops-on-error), default, error (API abort → skeleton forever) |
| Workshop | jobs, staff, templates, settings | jobs | default, empty (FULLFLOW e2e.admin 0 jobs), settings language/password (P2.5 now covered visually) |
| Technician | — | bay 390, bay 1024 (Arabic), job board (read-only), summary, summary expanded, profile, language picker, sync screen (Arabic), sign-in EN+AR | default, RTL Arabic, FR partial, 404 page, sync-empty |

Not captured this wave (honest gaps): platform categories/option-sets/inspection-templates tabs as separate routes (tabs within items page), item create stepper screens, workshop overview/calendar, job create form, technician item-assessment entry sheet (completed jobs only in this wave; entry covered by FULLFLOW API+demo evidence), new-job/edit forms. Deep-link+hard-refresh applied to every captured route (Playwright goto = full load): all rendered, no blank/404 except intentional bogus route (404 page PASS).

## Screen results (expected vs actual)

- **Platform Dashboard 1440/390 (evidence/Q3/platform_dashboard*):** loaded PASS; counts reproduce known D-A2 family (Flow Created `0 +37`). 390px: range segmented control clips “30D” (`3…`) — S3 responsive defect (A-FF-14). Loading state: skeleton persists ≥6s on cold load (first capture), then renders.
- **Platform Workshops:** list PASS (5 workshops, E2E-Workshop Disabled chip correct post-cleanup); keyboard: Tab from search moves focus to nav Dashboard with visible focus ring (focus visible PASS; order wraps nav-first — partial).
- **Platform Items 390:** tabs clipped (Inspection Templates cut), three duplicate “In review” filter chips (also at 1440) — counts header changed 32→31 published after E2E item retire (consistent).
- **Platform API-down (route abort):** Workshops hangs on skeleton indefinitely, no error/retry — **still-open D-34 family, now also reproduced on platform** (A-FF-15).
- **Workshop Jobs 390:** status chip row clipped horizontally (Approved half-visible; scrollable presumably) — S3.
- **Workshop Templates:** source/status filter counts coherent (All 4 = Workshop 3 + Platform 1); retired E2E template shows v2 Retired.
- **Workshop Settings (P2.5):** language list (5) + change-password with strength meter 0/4 visible — PASS visually; persistence after reload not re-verified (language switch persistence proven on technician).
- **Technician Bay 390/1024:** KPIs match rows (2 jobs/2 done e2e.tech; 3 jobs tech.a at 1024 Arabic), Done-today expansion PASS, read-only board + summary PASS (75/C, issues/evidence counts), disabled e2e.tech session ejected to Arabic sign-in at 1024 (correct behaviour).
- **Technician language:** EN→FR (partial: “Done today”, “4 unread” stay English) → AR full RTL flip PASS. Sign-in Arabic toggle click did not flip sign-in chrome in FULLFLOW attempt (still-open minor).
- **Zoom 200% / offline / error-retry / destructive confirms / Escape-closes:** not re-executed this wave beyond FULLFLOW evidence (tech 195px break D-33 stands from FULLFLOW N-04; offline D-C2 stands unverified-online-only). Marked NOT RUN here rather than silently skipped.

## Branch executions loaded from API (Q3 item 15)

Job cancel PASS (CANCELLED), reschedule PASS with correct `{scheduledAt, reason, version, durationMinutes}` (missing duration → 422 DURATION_INVALID), reject on non-submitted correctly 409, staff transfer A→B→A PASS (hierarchy verified), template clone PASS (then retired), real bulk-approve fr ITEM PASS (approved 34; safety-critical excluded, 67 remain pending by design), per-item generate **BLOCKED-by-design** (no per-entity generate endpoint; backfill/UI Generate-50 are bulk), signature undo/clear + draw-markup **NOT RUN** (canvas coordinate interaction; API evidence/markup-caption path covered in FULLFLOW E16).
