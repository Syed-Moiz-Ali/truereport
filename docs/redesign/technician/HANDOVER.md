# Technician App — Torque rebuild handover

This document closes the T0–T8 Torque rebuild of the Technician app
(`client/apps/technician_app`). The design rules live in
[`DESIGN.md`](DESIGN.md); the measured audit trail in
[`AUDIT.md`](AUDIT.md); the replacement plan in [`KILL.md`](KILL.md).
This file is the operating manual: why the rebuild happened, the
rules every screen now follows, how to extend the app safely, and
what is knowingly left undone.

## 1. What was rebuilt and why

The legacy technician app was two generations deep: Pit Lane screens
(pit kit widgets, raw tokens, `Job #<uuid>` identities, invented
status fallbacks, a "Use server" button that resolved conflicts
without applying anything) next to earlier queue screens, with three
different homes for the same flows and numbers that could disagree
between screens (summary hero "Grade B" vs receipt "B").

The rebuild (waves T0–T8, see §3) replaced the presentation layer
screen by screen behind the existing API and the existing offline
store — no endpoints were added or changed; the one deliberate
exception is two additive, engine-tested store methods for honest
conflict resolution (T6). One design language ("Torque",
[`DESIGN.md`](DESIGN.md)) and one kit (`lib/src/ui/torque/`) now
serve every screen. Each wave landed as its own commit with the
full suite green and goldens regenerated from real-font
screenshots. Legacy screens were deleted only when their
replacement shipped in the same wave; the Pit kit itself was
deleted in T8 once the last two Pit screens landed.

## 2. The Torque rules

Enforced by tests where machine-checkable (hygiene ratchets, bundle
parity, goldens) and by review otherwise:

1. **Family palette + density.** Torque shares Platform/Workshop
   Admin geometry and type exactly (`torque_palette.dart` /
   `torque_tokens.dart`, parity-guarded against drift). Only
   density differs: glove-sized rows and controls for one-handed
   bay work.
2. **Thumb zone.** The one primary action of every screen sits in
   the bottom third at 56px, capped at 360px wide page-level
   (sheet/modal footers may fill their contained width). Content
   reserves footer height + 16 so the last row is never covered.
3. **Glove targets.** Nothing tappable under 48px; list rows 60px,
   agenda rows 88px. Separators and badges are never the only hit
   area.
4. **One signal colour per meaning.** Emerald (`accent`) is the
   primary action colour; amber (`warning`) is state-only
   ("needs you": queued, conflict, required); green (`success`)
   only for done/approved; red (`danger`) only destructive or
   blocked. Status is always chip + label, never colour alone.
5. **Offline state is always visible when it matters.** Queued,
   syncing, conflict and offline state render in screen chrome
   (dock status strip, queue panel, banners) — a technician never
   wonders whether work is saved. No invented progress, counts, or
   timestamps: every number traces to a served value or a store
   query.
6. **Light only.** No dark mode and no dark surfaces, with one
   deliberate exception: the photo-markup viewport letterbox
   (stroke contrast against bright paintwork); all surrounding
   chrome stays light.
7. **No Material chrome.** No `AppBar`, `Card`, `ListTile`, or
   `CircularProgressIndicator` in feature code (skeletons and
   determinate progress instead). The two router-local pages in
   the no-touch router are grandfathered and allowlisted.
8. **No raw colours or strings.** `Color(0x…)` lives only in
   `torque_palette.dart`; `Colors.*` is zero. Every visible string
   is an l10n key in all four bundles; the parity guard freezes
   the remaining ES/FR/AR translation debt exactly (§6).
9. **400-line cap.** No UI file over 400 lines; bigger screens
   split into controller + section widgets. The only oversized
   files are four logic files (models/store/API/queue).
10. **One modal rule.** `showTorqueModal` is the only entry point:
    centred dialog at ≥600px, bottom sheet below (radius 20/24,
    barrier dismiss, focus handled). Dialogs are for decisions;
    sheets for pickers and confirmations.
11. **Count integrity.** Every header count is derived from the
    same list its rows render (DESIGN QA item 9). Score/grade
    render through the single `ScoreGradeBlock` — served values
    verbatim, never computed client-side.

## 3. Wave list (commit hashes)

| Wave | Scope | Commit(s) |
| --- | --- | --- |
| T0 | Audit, harness, Torque freeze, guards | `0ce07292` |
| T1 | Torque kit, shell, sign-in | `620d1c28` |
| T1.1 | Family palette/theme re-freeze | `f62fa53f` |
| T2 | Bay board | `d2321e0e` |
| T2.5 | Enterprise bay anatomy | `5f7c4b2d` |
| T2.5.1 | Count integrity + tablet composition | `52a43bde` |
| T3 | Job board | `721bc6fe` |
| T3.1 | Job-board fit + row density | `5a91a816` |
| T4 | Item assessment (controller + sheet) | `faf0862b` |
| T4b | Evidence pipeline (capture/strip/viewer/markup) | `0789a347` |
| T5 | Review flow (summary/signature/completed) | `f38e8c11` |
| T6 | Sync + conflicts (honest resolution) | `342dfcb0` |
| T7 | Profile, language sheet, inbox | `d6afcb95` |
| T8 | Final sweep + handover (this commit) | see `git log` |

## 4. How to add a screen

1. **Read DESIGN.md first.** Borrow the closest existing screen's
   anatomy (header, sections, pinned footer) before inventing a
   layout; the QA checklist there is the acceptance bar.
2. **Copy first.** Every string gets a key: values in all four
   bundles under `server/src/main/resources/i18n/technician/`, a
   Dart constant in
   `client/packages/l10n/lib/src/ui_messages/keys/technician_keys.dart`.
   Translate genuinely — new keys must not join the frozen
   identical-to-English debt sets in
   `test/l10n/key_parity_test.dart`.
3. **Build with the kit.** `TorqueSurface`, `TorqueButton`
   variants, `TorqueStatusChip`, `TorqueSectionHeader`,
   `showTorqueModal`. Colours only from `TorquePalette`. One
   filled primary in the thumb zone.
4. **Split under 400 lines.** Page (state) + header/sections/rows
   files; pure derivations in a `*_derived.dart` or `*_format.dart`
   so they unit-test without widgets. New files must be imported
   somewhere in `lib/` (the dead-file guard fails otherwise).
5. **Tests.** Behaviour tests (routing, payloads, states) plus a
   shots file: 390, RTL, 200%, and a ≥768 size, DPR 1.0 real
   fonts. Add the screen's strings to the test message map.
6. **Guards.** `flutter test test/hygiene_test.dart
   test/l10n/key_parity_test.dart` must stay green; allowlists
   only shrink.

## 5. How to run goldens

From `client/apps/technician_app`:

```powershell
flutter test test/jobs/bay_shots_test.dart                  # one screen, verify
flutter test test/jobs/bay_shots_test.dart --update-goldens # regenerate
flutter test                                               # full suite
flutter analyze
```

Goldens are real-font, DPR 1.0 shots. A change is only accepted
when a fresh `--update-goldens` run over the touched suites
produces **zero diffs** on re-run (reproducibility check, run at
T8). Delete any `test/**/failures/` directories a failing run
leaves behind — they are gitignored and never committed.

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

## 5b. Integration (E2E) seam

`integration_test/technician_edges_test.dart` drives the real app against
the local API (runner: `tools/e2e/run_integration.ps1 -App technician`).
On web the photo picker is a native file dialog that no test can drive, so
the app has one compile-time seam: `--dart-define=E2E_FAKE_PICKER=true`
makes `EvidenceCaptureService` return an in-memory 640x480 JPEG instead.
It is a `bool.fromEnvironment` constant, off by default - the production
capture path is unchanged.

## 6. Known gaps (deliberate, tracked)

- **No vehicle photo field is served for list tiles.** Bay/job
  rows show the branded placeholder (sunken tile + car glyph).
  That placeholder is the honest state; a real photo needs a
  served thumbnail field first.
- **Not served, therefore not shown:** bay number, shift hours,
  estimates, last-synced timestamps, and any signature GET. The
  completed screen's signature line reflects only the served fact
  (no `SIGNATURE_MISSING` blocker ⇒ "Signature captured"); signer
  name/time are never invented. Sync omits "Last synced" and
  "Synced today" for the same reason.
- **~30 audit/action codes beyond the localized set** render
  through the humanized-words fallback (sentence-cased, never raw
  enums). This is a platform-side catalog gap: add bundle keys
  when those codes gain approved copy.
- **Content-type enum labels live in Postgres seed data**
  (`reference_domain`, `domain_key = 'content-type'`). The client
  resolves served `labelKey`s through the active bundle and falls
  back to humanized English when a record/key is missing.
- **ES/FR/AR bundle debt is frozen, not hidden.** Missing-key and
  identical-to-English sets live in
  `test/l10n/key_parity_test.dart` as exact-set guards; new keys
  must land translated in all four bundles (T8 swept the last
  feature-side gaps this wave touched).
- **No dark mode, by design.** Light-only Torque; the markup
  viewport letterbox is the single documented exception
  (DESIGN.md QA item 12).
- **Router-local grandfathered pages.** The no-touch router's two
  design-system/AppBar pages (unauthorized, not-found) remain
  allowlisted in the hygiene guard; everything else is Torque.
