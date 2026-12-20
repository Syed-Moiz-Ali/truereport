# 07 — UI/UX Audit

*Phase B · HEAD `d844a814` · **Rendered review BLOCKED**: no running backend, no apps booted, no Playwright target. This document records what can be said from code and test artefacts, and what cannot.*

## What cannot be assessed in this session

Desktop/tablet/mobile responsiveness in the real app, typography, spacing, loading/empty/error states, confirmation dialogs, keyboard/touch usability, dark mode, RTL rendering. The brief requires screenshots as evidence; none could be captured. They are marked **UNVERIFIED**, not passed.

## Evidence that quality machinery exists (code-verified)

- 5,105 PNG goldens in the repository overall; dedicated shots suites per app (e.g., `templates_shots_test`, `builder_shots_test`, `signin_shots_test`, `option_sets_shots_test`).
- Accessibility tests (`a11y_test.dart` in workshop, semantics tests in all three apps).
- RTL goldens exist (e.g., `option_sets_390_rtl.png`, `item_edit_390_rtl.png`, `signin` RTL shots), and the bundled locale set is en/ar/es/fr with RTL driven by locale.
- Responsive breakpoints are explicit in primitives (`PtBreakpoints`, `TorqueTokens.bpMedium`), and pages branch on them.
- Shared kits per app (Control Room / Bench / Torque) are consistently named in the feature code, though the technician app also pulls the shared `design_system` (two kits).

## Code-level UX findings (verified this session where cited)

| ID | Severity | Finding | Evidence |
|---|---|---|---|
| UX-01 | P2 | Technician has no change-password screen | grep: 0 hits in technician lib |
| UX-02 | P3 | Two UI kits in the technician app | imports of both `ui/torque` and `design_system` |
| UX-03 | P3 | Platform router retains ~15 legacy redirect paths | `platform_router.dart` redirect table (intentional bookmark safety) |
| UX-04 | P3 | Empty `admin_app` directory can confuse tooling/humans | `client/apps/admin_app` (0 files) |
| UX-05 | P4 | Dark mode: workshop app pins `ThemeMode.light`; platform/technician behaviour needs runtime check | `workshop app.dart` |

## Form-field hygiene (technical inputs)

Code review of the audited editors (earlier reads) found codes/slugs mostly auto-generated (category/option/document slugs derive from names; template code generated for workshop templates). Legitimate business inputs (VIN, plate, odometer, DTC) remain user-entered. The item editor still exposes a raw `labelKey` field with validation (`OPTION_VALUE` label key) — a technical field a normal admin should not see by default. **P3.**

## Verdict

**UNVERIFIED for visual quality; CONDITIONALLY ACCEPTABLE for structure.** The presence of goldens, RTL and a11y tests across apps is strong process evidence, but without a runtime this audit cannot honestly certify the UI as premium, consistent or accessible. A Playwright pass on a staged environment is required before pilot.
