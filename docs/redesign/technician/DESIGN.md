# Technician — Torque design brief (frozen at T0, re-frozen at T1.1)

**Torque.** A technician stands at a car, often one-handed, often gloved, in a
bright bay. The app is an instrument cluster, not a dashboard: a small number
of large, legible instruments, one clear next action, state you can read at
arm's length.

**The one-line test:** *"Does this make the next item faster and harder to get
wrong?"* If a change doesn't, it doesn't ship in this wave.

## Family freeze (T1.1)

Torque joins the shared product family: **geometry and type are intentionally
identical to Platform Admin (`pt_palette.dart`/`pt_tokens.dart`) and Workshop
Admin (`ws_palette.dart`)** so the three apps read as one product. Only
density (glove-sized rows/controls) and state semantics (amber state colour,
always-visible sync strip) differ. Palette, shape, lift, and the type scale
below are the family values verbatim; `test/ui/torque_token_parity_test.dart`
fails on any drift between this table and `torque_palette.dart` /
`torque_tokens.dart`.

## Non-negotiables (every later wave is judged against these)

1. **One-handed reach:** the primary action of every screen sits in the
   bottom third (thumb zone). Secondary actions may live above; the primary
   never requires a stretch or a second hand to steady the phone.
2. **Glove targets:** list rows 60 px tall; controls ≥ 56 px; nothing tappable
   under 48 px. Separators and badges are never the only hit area.
3. **Accent rule:** **emerald (`accent`) is the primary action colour.**
   **Amber (`warning`) is state only** — "needs you": pending, queued,
   conflict, required. **Green (`success`) only for done/approved.** **Red
   (`danger`) only for destructive or blocked.** Everything else is
   ink/muted/canvas. Amber never means primary, selection, or decoration.
4. **Tabular numerals** for every count, progress and measurement
   (`FontFeature.tabularFigures()`), live and in goldens.
5. **Offline state is always visible when it matters** — queued, syncing,
   conflict, offline are rendered in the screen chrome (status strip above
   the dock), never hidden behind navigation. A technician must never wonder
   whether work is saved.
6. **Light theme only.** No dark mode and no dark surfaces — sole exception:
   the photo-markup viewport letterbox (QA item 12), deliberate for stroke
   contrast; all surrounding chrome stays light.
7. **No Material chrome:** no `AppBar`, no `Card`, no `ListTile`, no
   `CircularProgressIndicator`. (The two router-local pages in the no-touch
   router are grandfathered and allowlisted today; see AUDIT.)
8. **No raw colours.** Tokens only (`Color(0x)` lives solely in
   `torque_palette.dart`; the legacy `pit_tokens.dart` holdout was
   deleted with the pit kit in T8 — `Colors.* = 0`).
9. **Every screen has:** loading, empty, error+retry, offline, RTL, and
   200%-text states — shot at 390, RTL, and 200% like the platform app.
10. **No file over 400 lines.** A screen that needs more becomes a controller
    + section widgets. The T0 allowlist (19 files) only shrinks.

## Palette (Torque tokens — family values)

| Token | Value | Use |
| --- | --- | --- |
| `canvas` | #F6F7F8 | app background |
| `card` | #FFFFFF | cards, sheets, rows |
| `rail` | #FBFCFC | resting panels, rail surface |
| `sunken` | #F1F3F2 | wells, skeleton base, track fills |
| `track` | #ECEFEE | progress tracks, strong wells |
| `border` | #E7EAE9 | hairlines |
| `ink` | #171A18 | primary text |
| `muted` | #69706C | secondary text |
| `accent` | #006C49 | primary action (emerald) |
| `accentHover` | #00583C | primary pressed/hover |
| `accentSoft` | #E7F2EC | tonal button wash, selected states |
| `onAccent` | #FFFFFF | text on accent |
| `focus` | #006C49 | focus ring = accent |
| `success` | #15803D | done/approved/synced |
| `successSoft` | #E9F5EE | success wash |
| `warning` | #B45309 | state: pending, queued, conflict, required |
| `warningSoft` | #FDF1E3 | warning wash |
| `danger` | #B42318 | destructive, blocked, failed |
| `dangerSoft` | #FDECEA | danger wash |
| `lift1` | #14171A18 #14171A18 | card shadow (0,1,2) + (0,8,20) |
| `lift2` | #1A171A18 | raised shadow (0,16,40) |

Semantic discipline: emerald is the action colour everywhere (primary
buttons, active tab, focus). Amber is never decoration, selection, or a
button fill — it only ever says "this needs you". Green never means primary
unless the action *is* completion/approval; red never means "attention"
(that's amber); red means stop/destroy/blocked.

## Shape

| Token | Value | Use |
| --- | --- | --- |
| `radiusCard` | 20 | cards, dialogs |
| `radiusLarge` | 24 | large panels |
| `radiusControl` | 14 | buttons' inner radius reference |
| `radiusField` | 14 | text fields |
| `radiusPill` | 999 | buttons, pills, badges (stadium) |
| `radiusSheet` | 24 | bottom-sheet top corners |

## Type scale (mirrors PtType exactly)

Built on the same design_system text function (`Fx.text`) as the other apps.
Sentence case everywhere (no Title Case labels). Numerals tabular where the
role is numeric (`number`, `stat`) or via the `tabular()` flag.

| Role | Size / line | Weight | Tracking | Use |
| --- | --- | --- | --- | --- |
| display | 30 / 36 | 700 | -0.5 | screen hero title |
| page | 28 / 34 | 700 | -0.4 | page title |
| section | 18 / 24 | 600 | -0.2 | section headers |
| cardTitle | 15 / 21 | 600 | 0 | card titles, row primary text |
| body | 14 / 20 | 400 | 0 | body copy, row secondary |
| meta | 13 / 18 | 500 | 0 | timestamps, counts (muted) |
| eyebrow | 11 / 15 | 600 | +0.6 | eyebrow labels (muted) |
| micro | 11.5 / 16 | 500 | 0 | micro labels (muted) |
| number | 14 / 20 | 600 | 0 | tabular numeric readouts |
| stat | 24 / 30 | 700 | -0.3 | tabular section stats |
| button | 14 / 20 | 600 | 0 | button labels (body + semibold) |

Minimum rendered text at 200% scale must remain tappable-legible: rows grow,
they never ellipsize (platform rule carried over).

## Spacing, sizes

- Spacing scale (4-pt): 4, 8, 12, 16, 20, 24, 32, 40. Screen gutter 16
  (phone) / 24 (expanded).
- Row height: **60** (list rows with primary+secondary text); single-line
  rows minimum 56.
- Controls: primary button height 56, pill (999) shape; icon buttons 48 min
  hit area with 24 icon; chips/pills height ≥ 32 but never the sole target
  for an action.
- Bottom action bar (primary): end-aligned pill, full-width up to the
  360 px page-level cap (QA item 11), 16 px above safe-area inset;
  content bottom padding reserves its height + 16.
- Elevation: `lift1` on cards over content, `lift2` on dialogs/menus;
  separation otherwise = hairline + surface contrast only.

## Motion

Motion tokens (`TorqueTokens`, formerly aliased by PitTokens): fast
120 ms, base 200 ms, slow 320 ms; enter ease-out cubic, exit ease-in. Respect
`MediaQuery.disableAnimationsOf` (zero-duration). No spinners-as-chrome:
loading = skeleton blocks (sunken, pulse at base duration) or a determinate
progress instrument (count x of y, tabular).

## States (every screen ships all six)

- **Loading:** skeleton rows at final geometry; no layout shift on resolve.
- **Empty:** ink icon + one-line cause + the one next action.
- **Error + retry:** danger-soft panel, plain cause, retry ≥56 px in the
  bottom third.
- **Offline:** persistent warning strip above the dock naming the state
  ("Offline", "{count} waiting to sync", "{count} conflicts", "Syncing")
  fed by `syncQueueStatusProvider`/`pendingOperationsProvider`/`connectivityProvider`;
  collapses to zero height when there is nothing to say.
- **RTL:** full mirroring via Directionality; numerals stay LTR tabular.
- **200% text:** rows grow to two lines max then wrap the block; primary
  action stays reachable in the bottom third (sticky bottom bar).

Disabled: ink at 38% on sunken, no ripple colour change. Focus: 2 px accent
ring, 2 px offset. Pressed: sunken wash, no scale animation on rows.
- **Modals:** one entry point (`showTorqueModal`) — centred dialog at
  ≥600 px, bottom sheet below. Dialogs are for decisions/confirmations;
  sheets for pickers. An action is only ever offered when the engine
  behind it really performs it (see conflict semantics below).
- **Timestamps:** absolute localized date/time from the served instant
  (Dubai wall-clock semantics in `shared/technician_intl.dart`). Nothing
  renders "now-relative" buckets from the device clock except through an
  injected-clock helper — run-date-dependent labels drift goldens and
  mislead in the bay. Dates never render raw ISO strings.

## Enterprise layer (T2.5)

The screens a technician lives on (Bay, sign-in) carry an enterprise
instrument layer on top of the family tokens. Tokens do not change; this
section governs *usage*.

### Type usage rules

- **display/page** — screen titles and the one hero number only.
- **section** — card titles, vehicle names, section headers.
- **cardTitle** — row primary text.
- **body** — secondary text under a primary.
- **Micro-label recipe** (metadata groups, KPI labels, section eyebrows):
  eyebrow style — 11/15, w600, letterSpacing +0.6, **uppercase**, muted.
  Uppercase is applied to the localized string at render time.
- **Value recipe:** tabular numerals, ink, at the largest size the slot
  allows (KPI values 20 px w700 tabular).
- **No number is ever plain body text.** Every count, progress, time and
  measurement renders tabular (the `number`/`stat` roles or `.tabular()`).

### Density grid

8 pt spacing rhythm; page gutter 16; card gutter 12; list rows 60; agenda
rows 88; section headers sit 24 above / 12 below their rows. No gap inside
a group exceeds 24.

### Status system

One component, `TorqueStatusChip`, tones assigned by meaning only:

| Tone | Meaning |
| --- | --- |
| amber (`warning`) | pending, queued, needs you |
| emerald (`accent`/`success`) | in progress, done, approved |
| rose (`danger`) | blocked, destructive, failed |
| neutral (`track`/`muted`) | assigned, idle, scheduled |

No other meaning may use amber. The LIVE/now chip is emerald (in progress);
scheduled-but-not-started is amber.

### Imagery

Vehicle photo: 1:1, radius 14 (`radiusField`), 96 px in the hero, 56 px in
agenda rows. When no photo is served, a branded placeholder (sunken surface
+ car glyph) — never an empty grey box.

### Composition

- Every scroll view ends with a hairline end rule and a meta footer
  (counts, offline/last-sync state when served).
- A section never renders when it has no rows.
- Empty states are designed: glyph + one-line cause + one action — never
  blank canvas, and the shift header/KPIs stay visible with real zeroes.
- One primary per screen, in the thumb zone (bottom third).
- **Score/grade:** one `ScoreGradeBlock` everywhere a score appears —
  served score and grade verbatim (tabular), "GRADE" eyebrow, muted
  "Not graded" chip and no number when ungraded. Never compute a grade
  or derive a band client-side.
- **Conflicts resolve for real:** "Use server" adopts the served
  payload locally (assessment + cached item, queued op dropped);
  "Keep mine" re-queues the local payload on the server assessment's
  version as the new base. The diff shows parsed field labels/values,
  never raw JSON, payload keys, or internal ids.

### Design QA checklist (per screen, before its wave closes)

1. **Hierarchy:** three levels visible at a glance (screen title → hero →
   rows).
2. **Density:** no vertical gap > 24 inside a group.
3. **Status completeness:** every row/job carries its status chip.
4. **Imagery:** every vehicle cell has a photo or the branded placeholder.
5. **Dividers:** groups separated by hairlines or surface steps, consistently.
6. **Micro-labels:** metadata groups use the uppercase micro recipe.
7. **One primary:** exactly one filled primary in the thumb zone.
8. **Thumb reach:** primary reachable one-handed; targets ≥ 48.
9. **Count integrity:** every section header count equals the number of
   rows rendered under it (0/1/N fixtures must agree) — header numbers are
   derived from the same list the rows render.
10. **No dead area** > 96 px inside any card.
11. **Primary width:** ≤ 360 px for page-level actions at any viewport
    width (never a full-bleed 1100 px button on tablet/desktop). A
    modal/sheet footer primary may fill the sheet width (contained
    card, not the page).
12. **Markup viewport:** dark ONLY inside the photo viewport — the
    photo is the subject and red strokes need contrast against bright
    paintwork; all surrounding chrome stays light Torque. (Amended
    T4b: the rest of the app remains light-only.)
13. **Last row not covered by the footer:** scrolled to the end, the last
    list row sits entirely above the pinned footer's top edge (list
    bottom padding = footer height + 16).

## What "done" means per wave

Analyze clean; full suite green; hygiene + parity guards green with
allowlist counts lowered or unchanged; per-screen goldens at phone / RTL /
200% + offline state shot; no file over 400 lines added; AUDIT debt table
updated if a number moved.
