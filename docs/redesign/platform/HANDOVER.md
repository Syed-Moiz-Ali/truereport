# Platform Admin — Control Room rebuild handover

This document closes the v1 redesign of the Platform Admin Flutter app
(`client/apps/platform_admin_app`). The per-screen anatomy lives in
[`DESIGN_CONTRACT.md`](DESIGN_CONTRACT.md); evidence screenshots per wave live
in [`v1/`](v1/README.md). This file is the operating manual: why the rebuild
happened, the rules every screen now follows, how to extend the app safely,
and what is knowingly left undone.

## 1. What was rebuilt and why

The legacy admin was a set of list-and-form screens built on ad-hoc widgets:
raw colour literals, hardcoded strings next to catalogued ones, free-text
filters that accepted codes the API would never serve, modals that were
bottom sheets at every width, and labels that clipped or ellipsised at phone
widths and 200% text. Numbers on dashboards could not be traced to a single
served value.

The rebuild (waves W0–W9, see §3) replaced the presentation layer screen by
screen behind the existing API — no endpoints were added or changed — under
one design language ("Control Room", `DESIGN_CONTRACT.md` §1) and one kit
(`PtPalette`/`PtTheme` tokens, `PtSheet`/`PtDialog` modals, `PtButton`,
`PtPill`, `PtSurface`, …). Each wave landed as its own commit with the full
test suite green and goldens regenerated from real-font screenshots. Legacy
screens were deleted only when their replacement shipped in the same wave.

## 2. The Control Room rules

These are enforced by tests where machine-checkable (hygiene ratchet, bundle
parity, goldens) and by review otherwise:

1. **One primary per surface.** Exactly one filled primary action per screen
   or modal (e.g. Export on Audit, Approve in the desk panel). Everything
   else is tonal, outlined, or ghost.
2. **Floating pill below 1024.** On phones the primary becomes a
   `PtFloatingAction` pill docked above the bottom nav, never covering
   content (pages reserve bottom clearance; the audit pager test asserts the
   pill and pager rects never intersect).
3. **One modal rule.** `showPtModal` is the only entry point: centred dialog
   at ≥768 px (20 px radius, header title + X, no drag handle, barrier/Escape
   dismiss, focus trapped), bottom sheet below 768 px. `PtSheet` selects its
   own chrome from the width; shell panels go through the same helper.
4. **No free text where a catalog exists.** If the API serves the option set
   (actions, entity types, roles, languages, scopes), the UI offers a select
   populated from the served values — never a text field that invites invalid
   codes. Unknown URL values fall back to the first served option, never an
   empty state.
5. **No raw codes.** Enum/code strings are never printed raw. Labels come
   from label helpers / `humanizeAuditCode`-style humanisation; selects
   display the label while sending the served code. Reason codes show their
   label only.
6. **No ellipsised or clipped labels.** Action labels never truncate at any
   width or at 200% text scale. Rows stack (≥44 px targets), footers
   re-measure and stack full-width, tables drop columns or move pills under
   actions instead of squeezing (Audit table: Reason column ≥1200, pill
   under action 1024–1199, stacked rows <1024).
7. **RTL and 200% hold.** Every screen is shot RTL and at 200% text scale;
   localized timestamps never use tabular figures (they pad the colon);
   tabular figures stay on ids.
8. **Bundle parity.** Every visible string is an l10n key in all four bundles
   (EN/AR/ES/FR under `server/src/main/resources/i18n/platform_admin/`), with
   a matching row in `COPY.md`. `test/l10n/bundle_parity_test.dart` fails if a
   referenced key is missing from any bundle (modulo the explicit
   `_knownGaps` allowlist, §6) or a test message map drifts from EN.
9. **Pages own padding; tokens only.** Layout padding comes from the page via
   `ptGutterInsets`; colours come from `PtPalette` — raw `Color(0x...)` and
   hardcoded `Text('…')` literals are ratcheted to zero outside the palette
   file and brand literals (`test/hygiene_test.dart`).

## 3. Wave list (commit hashes)

| Wave | Scope | Commit(s) |
| --- | --- | --- |
| W0 | Harness, baseline evidence, dead-code cleanup | `4eb0744d` |
| W1 | Control Room kit + adaptive shell (W1.1 golden copy) | `c81b9d14`, `fd523ec8` |
| W2 | Dashboard (W2.1 art direction, W2.2 density/jobs) | `2ef882c2`, `1f46173d`, `6d2c98d8` |
| W3a | Workshops index + form (W3a.1) | `fc93da1e`, `a90c419a` |
| W3b | Workshop record | `d3326c41` |
| W4a | Checklist hub/items/categories (W4a.1) | `f403e949`, `25cbecdd` |
| W4b | New item flow (W4b.1) | `9583fc80`, `25405c88` |
| W4c | Item edit workspace (W4c.1) | `f0ac0e73`, `fe870a87` |
| W4d | Evidence rules (W4d.1 guide images removed) | `5a15eca9`, `d553d442` |
| W4e | Issue fields editor | `75c11d63` |
| W4f | Measurement bands (W4f.1) | `99a3cbae`, `31a3b8da` |
| W4g | Option sets (W4g.1 deterministic goldens) | `606d87df`, `af9ab046` |
| W5 | Platform templates (W5.1) | `4c38c4bd`, `bfdf2b18` |
| W6 | Document types + config health | `d30cef4d` |
| W7a | Languages registry (W7a.1–W7a.4) | `d0067757`, `c41e6f6c`, `866b63cc`, `e1c51da4`, `cbfd4fb4` |
| W7b | Translation review desk (W7b.1) | `856a0698`, `eedbc305` |
| W7c | Translation jobs strip + safety-critical rows | `82c8c6ab` |
| W8a | Profile hub (W8a.5 keys+parity, W8a.6 bundle-seeded tests) | `d8427d4d`, `992ddd3c`, `8760735a`, `6dc8aa9b` |
| W8b | Audit log (W8b.1 table/modals/timestamps) | `297b1035`, `52a70629` |
| W9 | Final sweep + handover (this commit) | see `git log` |

Before/after evidence per wave: [`v1/README.md`](v1/README.md).

## 4. How to add a screen

1. **Contract first.** Add a section to `DESIGN_CONTRACT.md` (next number)
   describing anatomy, URL params, states, and which rule-2 primary it has.
2. **Copy first.** Every string gets a key: EN value in
   `server/src/main/resources/i18n/platform_admin/en.json`, a `COPY.md` row,
   a Dart constant in `client/packages/l10n/.../platform_admin_keys.dart`.
   AR/ES/FR: translate only from approved COPY rows — never invent; anything
   else goes into `_knownGaps` in the parity test with a comment.
3. **Build with the kit.** `PtSurface`, `PtButton` variants, `PtPill`,
   `PtSheet`/`showPtModal` for modals. Colours only from `PtPalette`.
   One filled primary; floating pill <1024 if the surface needs a primary.
4. **State in the URL** if the screen is filterable/deep-linkable: seed from
   query params, write back with `context.replace`, fall back to the first
   served option for unknown values. Options come from the API response
   (unfiltered page), never from code lists.
5. **Tests.** Functional tests (behaviour, API calls, URL sync) plus a shots
   file: every shots test calls `expectNoEmptyText` and `expectShot` at
   desktop, 1024, 390, RTL, and 390@200%. Add the screen's strings to the
   test message map (parity test keeps maps honest against EN).
6. **Evidence.** Sync changed goldens into `docs/redesign/platform/v1/<wave>/after/`.

## 5. How to run goldens

From `client/apps/platform_admin_app`:

```powershell
flutter test test/audit/audit_shots_test.dart            # one screen, verify
flutter test test/audit/audit_shots_test.dart --update-goldens   # regenerate
flutter test                                             # full suite
flutter analyze
```

Goldens are real-font, DPR 1.0 shots (`test/support/shot.dart`). A change is
only accepted when a fresh `--update-goldens` run over every shots suite
produces **zero diffs** (reproducibility check, run at W9). Delete any
`test/**/failures/` directories a failing run leaves behind — they are never
committed.

**Golden rendering platform.** These goldens are rendered on Windows at
DPR 1.0 with real fonts; CI renders and compares them on `windows-latest`
(Flutter 3.47.9). macOS/Linux contributors will see pixel diffs that are
not regressions — font rasterization and text layout differ by OS (and
`toLocal()` clock labels are timezone-sensitive, so fixtures must never
depend on the machine timezone). Regenerate goldens via the manual CI
workflow (`Regenerate goldens` job, `workflow_dispatch` in
`.github/workflows/ci.yml`, which uploads changed PNGs as artifacts and
never commits), never locally on another OS, and never accept a diff you
did not inspect.

## 6. Known gaps (deliberate, tracked)

- **Translation backlog — CLOSED for referenced keys (W10).** The 75 legacy
  keys that were allowlisted in `_knownGaps` (AR 11 / ES 58 / FR 65) now have
  approved COPY rows (224 rows total) and values in all four bundles;
  `_knownGaps` is empty. Two guards in `bundle_parity_test.dart` keep it
  closed: every COPY row must carry all four language cells matching the
  bundles, and every W10-closed key must differ from English unless it is in
  the `_identicalByDesign` exemption set (app display names
  `page.languages.app.technician`/`workshopAdmin` shipped untranslated in
  es/fr, the fr cognate `page.profile.administration`, and the symbol-only
  password mask). **W11 then closed wrong/untranslated copy:** a parity
  guard now requires every *referenced prose* key to differ from English in
  AR/ES/FR unless allowlisted per language in `_identicalByDesignByLang`
  (AR 5 / ES 23 / FR 22 names, tokens, emails, and shipped cognates;
  reported count 0). Fixes per language (FIX/BY-DESIGN): AR 62/5, ES 86/23,
  FR 72/20 (+2 correct cognates the fixes themselves produced, now
  allowlisted). Audit action names are localized via new `audit.action.*`
  keys (25 lifecycle codes in all four languages; other served codes fall
  back to the `activity.action.*` map, then to humanization). What remains,
  tracked here rather than in the allowlist:
  pre-existing identical-to-English values in the legacy stratum outside the
  closed set (multiword: ar 81 / es 53 / fr 8 shipped values byte-identical
  to EN — mostly older dashboard/workspace copy), and ~17 unreferenced EN
  keys absent from ar/es/fr that render nowhere. Tight-fit notes from W10:
  AR bulk-approve-with-skipped strings run ~20% longer than EN in a compact
  slot (wrap allowance needed); ES `page.profile.field.email` uses the
  long shipped label form ("Correo electrónico"). The `audit_1440_es`
  golden proves a Spanish session renders translated labels end-to-end.
- **Content-type enum labels come from server seed data (documented, W11.1).**
  Labels for the `content-type` domain (`contentTypeEnum` in
  `reference_status_lookup.dart`) are served as reference records: rows of
  Postgres table `reference_domain` (`domain_key = 'content-type'`, migration
  `V125__reference_taxonomy.sql`) whose `labelKey` the client resolves
  through the active bundle via `referenceStatusLabelFrom`. When a record or
  its key is missing, `referenceCodeLabel` falls back to
  `humanizeStatusCode` (English). Localizing these labels means adding
  bundle keys for the served `labelKey`s (and seed rows server-side) — a
  server-data change, out of scope for the client-only copy waves.
- **Unlocalized audit action codes (documented, W11.1).** Of the 89
  SCREAMING_SNAKE literals passed to server `audit(...)`/`audit.record(...)`
  calls, 71 are mapped in the client (`_auditPageActionKeys` +
  `_actionKeys`); the remaining 18 render through `humanizeAuditCode`
  (English): `DELIVERY_REQUESTED`, `DELIVERY_RETRIED`, `DRAFT`,
  `JOB_CLOSED`, `JOB_CONSENT_UPDATED`, `JOB_REOPENED`, `JOB_RESCHEDULED`,
  `JOB_UNASSIGNED`, `JOB_VEHICLE_PHOTO_DELETED`, `JOB_VEHICLE_PHOTO_INIT`,
  `JOB_VEHICLE_PHOTO_READY`, `PENDING_APPROVAL`, `REFERENCE_DOMAIN`,
  `REJECTED`, `REPORT_LOCALIZED_VERSION_CREATED`,
  `REPORT_RECEIPT_ACKNOWLEDGED`, `TEMPLATE_CLONED`, `TEMPLATE_DRAFT_SAVED`.
  (Some literals in that scan are entity-type arguments, not actions.)
  Add `audit.action.*` keys + map entries here when they surface in served
  data with enough volume to matter.
- **Glossary endpoint unused.** The backend glossary endpoint has no UI;
  nothing in the app calls it. Deliberately parked.
- **Transition editing removed.** The `status_transition` table and
  `PUT /reference/transitions` endpoints remain server-side but are
  deliberately unexposed; no client or service consumes them (verified),
  so runtime transition editing would change no behaviour. Re-introducing
  it requires wiring enforcement first.
- **No dark mode, by design.** Control Room is a light-only language; there
  is no dark theme to restore.
- **Native Arabic review deferred.** AR strings shipped from COPY were
  machine-/prior-wave supplied and have not had a native-speaker review pass;
  RTL layout is fully tested, copy quality is the open item.
- **Shell close button is 40 px.** The legacy shell sheet close control
  (`_SheetCloseButton`) predates the 44 px rule and was left as-is during the
  W9 modal migration; new code must use 44 px (`PtIconButton`).

## 7. W9 changes (final sweep)

- **Desk polish:** review panel order is now identity line → pills →
  "Requires individual review"; failed-jobs modal title carries the count
  via new key `page.translationReview.failedTitleCount`
  ("{count} strings couldn't be translated", EN now; AR/ES/FR allowlisted
  gaps until translations exist).
- **W10 — translation backlog closed.** All 75 formerly allowlisted keys
  authored in EN/AR/ES/FR terminology-matched to shipped neighbours (fixed
  AR glossary: workshop ورشة, checklist قائمة التحقق, report تقرير), COPY.md
  rows added (224 total; also fixed one pre-existing drifted es cell),
  `_knownGaps` emptied, COPY-completeness + identical-to-English parity
  guards added, and an `audit_1440_es` golden added. Before/after referenced
  gaps: AR 11→0, ES 58→0, FR 65→0; no key left untranslated (identical-by-
  design exemptions listed in §6).
- **W11 — ES/FR/AR read in their own language.** Wrong terms fixed in place
  (ES "Medida"→"Acción", "Tema"→"Elemento" family, garbled search
  placeholder, page-info word order; FR "Décision"→"Action"; AR pagination,
  profile title, desk verbs, export buttons), "(YYYY-MM-DD)" hints removed
  from all date labels, and every referenced identical-to-English prose key
  translated or explicitly allowlisted (§6). New `audit.action.*` keys
  (25) localize audit action names in table, detail, filters, and profile;
  unknown codes still humanize. Per-language goldens added and asserting
  translated labels: `audit_1440_{es,fr,ar}`,
  `translation_review_1440_{es,fr,ar}`, `templates_1440_{es,fr,ar}`
  (evidence in `v1/W8b`, `v1/W7b`, `v1/W5` after-folders). COPY.md grew to
  375 rows. Remaining follow-ups (unreferenced stratum, not guarded):
  shipped-identical unreferenced keys (e.g. FR `login.showcaseHeadline`,
  `page.audit.eyebrow`), some garbled AR neighbours not in the referenced
  set (audit search placeholder, several `page.profile.*` MT strings), and
  the ~30 served audit codes beyond the 25 localized (humanized fallback).
- **Visual nits:** profile password mask is measured to fit one line at every
  width/scale (stacked-button fallback at 390@200%); languages source-chip
  row scrolls horizontally with a 12 px trailing inset; audit phone bottom
  padding 120→128 and desktop "When" 13→14 px.
- **Shell modals:** bell/help/nav panels now go through `showPtModal`
  (centred dialog ≥768, sheet <768) — every modal in the app follows the one
  rule. New golden: `shell_notifications_dialog_1440.png` (no prior shell
  sheet goldens existed; the 390 sheet chrome is unchanged code).
- **Dead code:** removed 9 zero-reference legacy files (toolbar, context bar,
  checklist date/page-frame, impact dialog, language form rules, reference
  admin screens + dialogs + record form) and emptied the hygiene
  text-literal budget (ratchet now guards a zero baseline).
- **W11.1 — structural copy gaps closed.** Desk shortcut hints became four
  composable `shortcut.*` keys joined in code (letter first in LTR, last in
  RTL; hidden below 1024); desk field names resolve through `review.field.*`
  with humanized fallback (`reviewFieldLabel(strings, field)`); the parity
  guard now also covers every referenced `CommonKeys` key against all four
  common bundles (identical AR/ES common values fixed — e.g. AR
  edit/retry/discard/email/loading, ES refresh/email; `field.reason` was a
  shot-harness artifact, fixed by merging common bundles in the language
  shot loaders); audit reasons localize via `audit.reason.*` (14 codes,
  table + detail; there is no reason filter); ES sentence-case leftovers
  fixed ("Tipo de entidad" family; FR scan clean). Audit/desk/templates
  language goldens regenerated (9). Content-type enum labels and the
  remaining unlocalized audit codes are documented in §6.
- **Goldens changed (18):** audit `1024/1440/filtered/detail_sheet/export_menu`;
  languages `390_200/390_rtl`; profile `390/390_rtl`; translation
  `1440/filtered/selected/progress/failed_banner/failed_sheet/reject_sheet/
  bulk_approve_sheet`; shell `notifications_dialog_1440` (new). Evidence
  synced into the corresponding `v1/*/after/` folders.
