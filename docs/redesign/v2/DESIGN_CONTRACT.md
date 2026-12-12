# Pit Lane — Bay Board Design Contract

## Design Brief
- **Product feeling**: Precise, calm, field-proof.
- **Reference energy**: Linear (density, speed) + Stripe (number-first blocks) + automotive instrument cluster (tabular numerals, one signal colour, no decoration).
- **Signature idea**: **THE BAY BOARD** — Bay Home is a board of car tiles (one `LIVE` hero + 2/3-column grid), Job Board is a 2x3/3x2 grid of section tiles + items, and Item Decision is a 90% modal sheet over the Job Board. Paired with **THE 30-SEGMENT FILL** (`PitMiniProgress`) once on the LIVE tile and once under `PitJobHeader`.
- **Anti-goals**: Dashboard header, 3-KPI card, inline filter chips, vertical run-sheet spine, full-screen item form, top bar that turns into a vehicle hero, card-in-card, danger red used for selection, raw codes/enums/ISO dates/HTTP statuses, Material `AppBar`/`Card`/`ListTile`/`CircularProgressIndicator`.
- **The one-line test**: *"Does this make the next item faster and harder to get wrong?"*

## Usage Rules & Layout Rules
- **Bay Home (`/jobs`)**: Top bar (`56`, gutter `16`, `"Bay"` + date + filter icon + bell icon) -> `LIVE` `PitCarTile` (`PitLiveMark`, `26/32` vehicle, `PitPlate`, `PitMiniProgress`, single primary `"Continue inspection"`) -> one-line shift summary (`"2 to start · 1 in progress · 1 done"`) -> `"Later today"` 2-column (390) / 3-column (>=1200) grid of compact `PitCarTile`s (`minHeight: 148`) -> `"Done today · 1"` row + hairline end rule. At `1440`: `96` rail + `1120` board (`720` LIVE + `380` right panel; `3`-column grid below).
- **Job Board (`/jobs/:id`)**: `PitJobHeader` (`<=96`, back `48`, vehicle `16/22`, dense `PitPlate`, `"Summary"` text action) -> 4px `PitMiniProgress` -> 6 `PitSectionTile`s (`2x3` at 390, `3x2` at >=1200, `minHeight: 96`) -> `"Brakes & Tyres · 3/5"` + `"Jump to next"` -> `PitList` of `PitItemRow`s (`64` high) -> single primary `"Open next · {item}"` (`56`). At `1440`: `1120` two-pane (`400` section board + `688` item list + primary).
- **Item Decision Sheet**: `PitDecisionSheet` (`90%` height, bottom-pinned on `<600`, centered `maxWidth: 720` on `>=600`, radius `24`, scrim `0.36`) over the Job Board. `PitList` of three 72-high result rows (`ink` leading bar + check on selected), expandable `"More options"` row, conditional `"Issue details"`, `"Photos & video"` strip (`72x72` tiles + warning `PitNote`), `PitField` notes, pinned footer (`Skip` + `"Save & next"`).
- **Lists (`PitList` + `PitRowStyle`)**: Homogeneous lists use one surface with hairline `PitDivider(indent: true)`.
- **Text Scaling**: Display headlines clamp at `1.2x` (`maxScaleFactor: 1.2`); body, labels, and controls scale to `2.0x`.

## Contrast Table (WCAG AA: body >= 4.5:1, UI >= 3.0:1)

| Pair | Foreground | Background | Ratio | Pass? |
| --- | --- | --- | --- | --- |
| Primary text on canvas | `#14160F` | `#F5F4EF` | 16.5:1 | PASS (AAA) |
| Secondary text on canvas | `#565B52` | `#F5F4EF` | 6.3:1 | PASS (AA) |
| Meta text on canvas | `#63685F` | `#F5F4EF` | 5.0:1 | PASS (AA) |
| Primary text on surface | `#14160F` | `#FFFFFF` | 18.1:1 | PASS (AAA) |
| Accent on surface | `#006C49` | `#FFFFFF` | 6.6:1 | PASS (AA) |
| On-accent on accent | `#FFFFFF` | `#006C49` | 6.6:1 | PASS (AA) |
| Focus ring on surface | `#0B63CE` | `#FFFFFF` | 5.8:1 | PASS (AA UI) |
| Status pills (all 6 tones) | — | — | 5.4:1 – 8.2:1 | PASS (AA/AAA) |

## Primitives Contract

| Primitive | Purpose | States | Semantics & Focus | Reduced Motion |
| --- | --- | --- | --- | --- |
| `PitPress` | Base interactive wrapper | default, hover, focus, pressed, disabled | `button: true`, `selected`, 2px `focus` ring | `Duration.zero` |
| `PitButton` | Action button | primary, tonal, ghost, danger, text, loading | `PitPress` + inline loader | `PitPress` |
| `PitIconButton` | 48x48 icon action | default, selected, disabled | `tooltip` as `semanticLabel` | `PitPress` |
| `PitField` | Labeled text input | default, focus, error, helper | Label above, error border+icon+text | N/A |
| `PitCard` / `PitList` / `PitRow` | Surfaces & grouped lists | `plain`/`card`, selected (`ink` bar) | `PitPress` when tappable | `PitPress` |
| `PitJobHeader` | Compact pushed header | `<=96` high, `maxWidth: 1120` | Back `48`, dense `PitPlate`, LTR meta | N/A |
| `PitPlate` | Vehicle plate badge | default (`28`), `dense` (`24`) | `excludeSemantics: true`, LTR | N/A |
| `PitStatus` | Dot + `11.5` label | 6 tones | `excludeSemantics: true` | N/A |
| `PitMiniProgress` | 30-segment job fill | `done`/`total` | `label` + `value` (`12 of 30 assessed`) | N/A |
| `PitCarTile` | Bay car tile | `live`, `compact`, `done` | Whole tile tappable via `PitPress` | `PitPress` |
| `PitSectionTile` | Section grid tile | complete, current, empty | `2px` `ink` border + `accentSubtle` | `PitPress` |
| `PitItemRow` | Checklist item row | pending, current, done, attention, defect, skipped | `64` high, `3px` accent bar on current | `PitPress` |
| `PitDecisionSheet` | 90% modal item sheet | bottom-pinned (`<600`), centered (`720`) | `FocusScope(autofocus: true)` | `Duration.zero` |
