# Technician — Torque design brief (frozen at T0)

**Torque.** A technician stands at a car, often one-handed, often gloved, in a
bright bay. The app is an instrument cluster, not a dashboard: a small number
of large, legible instruments, one clear next action, state you can read at
arm's length.

**The one-line test:** *"Does this make the next item faster and harder to get
wrong?"* If a change doesn't, it doesn't ship in this wave.

## Non-negotiables (every later wave is judged against these)

1. **One-handed reach:** the primary action of every screen sits in the
   bottom third (thumb zone). Secondary actions may live above; the primary
   never requires a stretch or a second hand to steady the phone.
2. **Glove targets:** list rows 60 px tall; controls ≥ 56 px; nothing tappable
   under 48 px. Separators and badges are never the only hit area.
3. **One signal colour:** amber = needs you (pending, queued, conflict,
   action required). Green = done/approved only. Red = destructive or
   blocked only. Everything else is ink / muted / canvas.
4. **Tabular numerals** for every count, progress and measurement
   (`FontFeature.tabularFigures()`), live and in goldens.
5. **Offline state is always visible when it matters** — queued, syncing,
   conflict, offline are rendered in the screen chrome, never hidden behind
   navigation. A technician must never wonder whether work is saved.
6. **Light theme only.** No dark mode, no dark surfaces (photo markup's dark
   island is a legacy exception to be removed with that screen, not extended).
7. **No Material chrome:** no `AppBar`, no `Card`, no `ListTile`, no
   `CircularProgressIndicator`. (The two router-local pages in the no-touch
   router are grandfathered and allowlisted today; see AUDIT.)
8. **No raw colours.** Tokens only (`Color(0x)`, `Colors.* = 0` target).
9. **Every screen has:** loading, empty, error+retry, offline, RTL, and
   200%-text states — shot at 390, RTL, and 200% like the platform app.
10. **No file over 400 lines.** A screen that needs more becomes a controller
    + section widgets. The T0 allowlist (19 files) only shrinks.

## Palette (Torque tokens)

Torque replaces the pit palette's emerald accent with amber as the single
signal colour. Token names follow the existing `PitTokens` vocabulary where
the concept is the same, so waves can migrate names mechanically.

| Token | Value | Use |
| --- | --- | --- |
| `canvas` | #F6F7F8 | app background |
| `surface` | #FFFFFF | cards, sheets, rows |
| `surfaceMuted` | #FBFCFC | resting panels |
| `surfaceSunken` | #EFF2F0 | wells, skeleton base |
| `border` | #E3E7E5 | hairlines |
| `borderStrong` | #C9D1CC | emphasis edges, focus-adjacent |
| `ink` | #15181A | primary text |
| `ink2` (muted) | #5F6B66 | secondary text |
| `ink3` | #7A837E | tertiary text, placeholders |
| `inverse` | #101314 | inverted surfaces (rare; never a screen blocker) |
| `onInverse` | #F7F8F7 | text on inverse |
| `signal` (amber) | #B45309 | needs-you: pending, queued, conflicts, required |
| `signalStrong` | #92400E | pressed/strong signal |
| `signalSoft` | #FBF0DC | signal wash backgrounds |
| `onSignal` | #FFFFFF | text on signal |
| `done` (green) | #15803D | done/approved/synced |
| `doneSoft` | #E9F5EE | done wash |
| `danger` (red) | #B42318 | destructive, blocked, failed |
| `dangerSoft` | #FDECEA | danger wash |
| `focus` | #B45309 | focus ring = signal colour |
| `scrim` | rgba(21,24,26,0.32) | modal barrier |

Semantic discipline: amber never means "selected tab" or decoration; green
never means "primary action" unless the action *is* completion/approval;
red never means "attention" (that's amber); red means stop/destroy/blocked.

## Type scale

Plus Jakarta Sans (shipped faces; see `flutter_test_config.dart`). All
numerals tabular. Sentence case everywhere (no Title Case labels).

| Role | Size / line | Weight | Use |
| --- | --- | --- | --- |
| display | 28 / 32 | 800 | screen hero number only (progress % on job board) |
| title | 20 / 24 | 800 | screen title |
| section | 16 / 20 | 700 | section headers, row primary text |
| body | 15 / 21 | 500 | row secondary, body copy |
| meta | 13 / 17 | 500 | timestamps, counts, captions |
| micro | 11 / 14 | 600 | eyebrow labels, pill text (letterspaced +0.4) |

Minimum rendered text at 200% scale must remain tappable-legible: rows grow,
they never ellipsize (platform rule carried over).

## Spacing, radius, sizes

- Spacing scale (4-pt): 4, 8, 12, 16, 20, 24, 32, 40. Screen gutter 16
  (phone) / 24 (expanded ≥700).
- Radius: controls 14, cards 16, sheets 24 (top corners), pills/badges full.
- Row height: **60** (list rows with primary+secondary text); single-line
  rows minimum 56.
- Controls: primary button height 56, radius 14; icon buttons 48 min hit
  area with 24 icon; chips/pills height ≥ 32 but never the sole target for
  an action.
- Bottom action bar (primary): full-width or end-aligned pill, 16 px above
  safe-area inset; content bottom padding reserves its height + 16.
- Elevation: none. Separation = hairline + surface contrast only.

## Motion

Existing PitTokens motion names are kept: fast 120 ms, base 200 ms,
slow 320 ms; enter ease-out cubic, exit ease-in. Respect
`MediaQuery.disableAnimationsOf` (zero-duration). No spinners-as-chrome:
loading = skeleton blocks (sunken, pulse at base duration) or a determinate
progress instrument (count x of y, tabular).

## States (every screen ships all six)

- **Loading:** skeleton rows at final geometry; no layout shift on resolve.
- **Empty:** ink icon + one-line cause + the one next action.
- **Error + retry:** danger-soft panel, plain cause, retry ≥56 px in the
  bottom third.
- **Offline:** persistent signal-amber strip or chip in screen chrome naming
  the state ("Offline · 3 queued"); queued work counts read from
  `syncQueueStatusProvider`/`pendingOperationsProvider` (existing wiring).
- **RTL:** full mirroring via Directionality; numerals stay LTR tabular.
- **200% text:** rows grow to two lines max then wrap the block; primary
  action stays reachable in the bottom third (sticky bottom bar).

Disabled: ink at 38% on sunken, no ripple colour change. Focus: 2 px signal
ring, 2 px offset. Pressed: surfaceSunken wash, no scale animation on rows.

## What "done" means per wave

Analyze clean; full suite green; hygiene + parity guards green with
allowlist counts lowered or unchanged; per-screen goldens at phone / RTL /
200% + offline state shot; no file over 400 lines added; AUDIT debt table
updated if a number moved.
