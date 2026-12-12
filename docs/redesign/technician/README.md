# Technician — Torque redesign docs

Index of the T0–T8 rebuild record for `client/apps/technician_app`.
Start with [`HANDOVER.md`](HANDOVER.md) for the operating manual.

| Document | What it is |
| --- | --- |
| [`HANDOVER.md`](HANDOVER.md) | What was rebuilt and why, the Torque rules, wave list with commits, how to add a screen, how to run goldens, known gaps. |
| [`DESIGN.md`](DESIGN.md) | The frozen Torque brief: palette/type/shape tokens, non-negotiables, enterprise layer, and the per-screen QA checklist. |
| [`AUDIT.md`](AUDIT.md) | T0 measured baseline plus per-wave addenda (ratchet movements T0→T8, decisions, deferred items). |
| [`KILL.md`](KILL.md) | The replacement plan: no-touch list, wave table with deletions and commit hashes, final decisions. |

## Waves

| Wave | Commit |
| --- | --- |
| T0 audit + freeze | `0ce07292` |
| T1 kit/shell/sign-in | `620d1c28` |
| T1.1 family re-freeze | `f62fa53f` |
| T2 bay board | `d2321e0e` |
| T2.5 enterprise bay | `5f7c4b2d` |
| T2.5.1 count integrity | `52a43bde` |
| T3 job board | `721bc6fe` |
| T3.1 fit/density | `5a91a816` |
| T4 item assessment | `faf0862b` |
| T4b evidence pipeline | `0789a347` |
| T5 review flow | `f38e8c11` |
| T6 sync + conflicts | `342dfcb0` |
| T7 profile + inbox | `d6afcb95` |
| T8 final sweep + handover | this commit (see `git log`) |

## Running checks

From `client/apps/technician_app`:

```powershell
flutter analyze
flutter test test/hygiene_test.dart test/l10n/key_parity_test.dart  # guards
flutter test test/jobs/bay_shots_test.dart --update-goldens           # regenerate one suite
flutter test                                                          # full suite
```

Goldens are real-font DPR 1.0 screenshots; a change is accepted only
when a fresh `--update-goldens` pass reproduces with zero diffs.
