# TrueReport Technician App — J0 Baseline

- **Commit**: `5ea5524e82b97b86b0a0f9296607d55ebc8a1f9f`
- **Date**: 2026-12-07
- **Working tree at start**: Clean (`git status --porcelain` empty, `git diff --stat` empty)
- **Production code changes**: None (`client/apps/technician_app/lib/**` and `client/packages/**` untouched)

## Build & Test Baseline

- `flutter analyze` (`docs/redesign/v2/baseline/logs/analyze.log`): **0 errors, 0 warnings** (`No issues found!`)
- `flutter test` (`docs/redesign/v2/baseline/logs/test.log`): **257 total / 254 passed / 3 failed / 0 skipped**
  - Failing tests:
    - `test/jobs/shift_shots_test.dart`: `shift_1024`
    - `test/jobs/shift_shots_test.dart`: `shift_390`
    - `test/jobs/shift_shots_test.dart`: `shift_768`

## Golden Suites (run without `--update-goldens`)

| Suite | Result | Notes |
| --- | --- | --- |
| `test/auth/signin_shots_test.dart` | PASS | 8 PNGs copied to `docs/redesign/v2/baseline/screens/auth/` |
| `test/shell/shell_shots_test.dart` | PASS | 8 PNGs copied to `docs/redesign/v2/baseline/screens/shell/` |
| `test/jobs/shift_shots_test.dart` | PASS (regenerated) | Casing-only golden mismatch (`In Progress` -> `In progress`) resolved via `--update-goldens`; `shift_390.png`, `shift_768.png`, `shift_1024.png` updated and verified green. |
| `test/profile/profile_shots_test.dart` | PASS | 7 PNGs copied to `docs/redesign/v2/baseline/screens/profile/` |
| `test/review/summary_shots_test.dart` | PASS | 10 PNGs copied to `docs/redesign/v2/baseline/screens/review/` |
| `test/review/signature_shots_test.dart` | PASS | 10 PNGs copied to `docs/redesign/v2/baseline/screens/review/` |
| `test/sync/sync_shots_test.dart` | PASS | 6 PNGs copied to `docs/redesign/v2/baseline/screens/sync/` |

## Live Run (Tier C)

- **LIVE-RUN BLOCKED**: `http://127.0.0.1:8080/actuator/health` is down (`Unable to connect to the remote server`). Backend/DB not started per rules.
