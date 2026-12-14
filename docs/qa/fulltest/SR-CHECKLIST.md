# FULLTEST S8 — human screen-reader checklist

Two sessions, each 12 steps. Record **PASS/FAIL** per step and paste the
announcement you heard into the notes column; findings go to
`docs/qa/fulltest/A11Y.md` (§ Manual passes) with the step number, the
spoken text, and the expected text.

Prerequisites: the stack running (backend `:8080`, apps `:8143/:8144/:8145`),
dev accounts (`platform@`, `admin.a@`, `tech.a@` `@truereport.test`; password
from the operator, never written here).

---

## Session 1 — NVDA on Windows

**Launch:** start NVDA (`Ctrl+Alt+N`), open Chrome at
`http://127.0.0.1:8143` for the platform dashboard, then
`http://127.0.0.1:8144` signed in as `admin.a@` for the workshop job review.
Use browse mode off (`NVDA+Space`) while inside form fields.

| # | Step | Listen for | Pass/Fail | Notes |
|---|---|---|---|---|
| 1 | Load platform sign-in | Page title and the portal heading are announced once, not twice | | |
| 2 | Tab to email, then password | Each field announces a meaningful name (email / password), not just "edit" | | |
| 3 | Submit with both empty | A validation error is announced for each field (and it is tied to the field) | | |
| 4 | Sign in as platform@ | After sign-in, the dashboard heading is announced; focus is not lost to the body | | |
| 5 | Dashboard KPI cards | Each card announces its label and its value as one unit | | |
| 6 | Toggle the 7/14/30-day range | The new range is announced (is it a live region?) | | |
| 7 | Open notifications from the header | The dialog is announced as a dialog; focus moves inside | | |
| 8 | Close the dialog (Esc) | Focus returns to the notifications button | | |
| 9 | Workshop app: open one job record | Page heading announced; tabs expose roles and selected state | | |
| 10 | Review tab: read the findings | Result, score and evidence counts are announced with context, not as loose numbers | | |
| 11 | Approve the job (confirm sheet) | The confirm sheet is a dialog; the destructive/primary action is named | | |
| 12 | Forget nothing trap: try to Tab out of the open sheet | Focus stays inside the sheet (no leak to the page behind) | | |

## Session 2 — VoiceOver on macOS/iOS

**Launch:** VoiceOver `Cmd+F5`; Safari at `http://127.0.0.1:8145` signed in
as `tech.a@`. Use the rotor (`Ctrl+Option+U`) for headings and form controls.

| # | Step | Listen for | Pass/Fail | Notes |
|---|---|---|---|---|
| 1 | Load technician sign-in | Heading announced once; the form fields are reachable by rotor | | |
| 2 | Email + password fields | Meaningful names; the reveal-password toggle announces Show/Hide password | | |
| 3 | Sign in | Post-login heading announced; no silent navigation | | |
| 4 | Bay list | Each job row announces reference, vehicle and status as one unit | | |
| 5 | Open a job item | Section and item counters announced ("Section 1 of 4 · …") | | |
| 6 | Answer with required evidence missing | The blocked-save reason is announced, not only shown visually | | |
| 7 | Take photo → markup | The markup canvas is reachable; the colour swatches announce Red/Amber/White | | |
| 8 | Draw a stroke, undo, clear | Undo/clear changes are announced (is the canvas state a live region?) | | |
| 9 | Save markup | Returning to the item is announced; the attached count updates | | |
| 10 | Summary screen | The score block and the blockers list read in a sensible order | | |
| 11 | Signature screen: sign | The pad is reachable; save gated on name+signature is announced | | |
| 12 | Sync screen with a queued item | Queue counters are announced when they change (live region?) | | |

---

## Automated pre-check (run 2026-12-14)

What the machine can prove before the humans confirm:

| Check | Result |
|---|---|
| Sign-in text fields labelled | **PASS** in all three apps (`signin_semantics_test.dart` per app, EN + AR for technician) |
| Sign-in submit button named | **PASS** workshop; platform/technician assert the Sign-in control is reachable by its label |
| Markup colour swatches labelled | **PASS** (`photo_markup_test.dart`: Red exposed, Amber/White absent as designed) |
| Markup/signature touch targets ≥ 48 px | **PASS** |
| Reveal-password toggle named | **FIXED (FULLTEST.4)** — real semantics label with button role and tap action on `TorqueIconButton` and the shared auth form; pinned by `signin_semantics_test.dart` |
| Sign-in field naming | **FIXED (FULLTEST.4)** — caption first, then hint/value/error; visible caption excluded from semantics so it is announced once; pinned in EN + AR |
| Counters as live regions | **AUTOMATED HALF DONE (F5a)** — counters are live regions with widget tests (`A11Y.md` §Live-region counters); a human must still confirm the announcements with NVDA/VoiceOver |
| Icon buttons with a semantics wrapper | 140 `IconButton(` sites vs 71 explicit `Semantics(` wrappers overall (not all are icon buttons) — humans confirm the unnamed ones |

The counter row is automated in F5a; sessions 1 and 2 above should still
confirm the announcements with a real screen reader and record the result
(the other two were fixed in FULLTEST.4).
