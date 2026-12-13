# FULLTEST.1 — plan

Goal: measurable full test coverage and certification against criteria **S1–S13** (see `CERTIFICATE.md` for the scoreboard). Tests and test infrastructure only; product changes only for genuine defects the new tests expose (fix + pin, one commit each).

## Waves

| Wave | Scope | Gate |
|---|---|---|
| F1 | Instrument + ratchet: JaCoCo check in `server/pom.xml`, Flutter coverage gate (`tools/ci/flutter_coverage_gate.py`), CI summaries, baseline here | Build fails on any drop below floor |
| F2 | Server domain tests by risk (auth → tenant authz → templates → items → translations/gate → jobs → assessments/conflicts → evidence → reports/public links → delivery → audit → sync → admin), then PIT | S1 (80/65, no package <50%) + S2 (mutation ≥60% scoped) |
| F3 | UI state matrix per route (loading/empty/error+retry/offline/RTL/200%) + semantics assertions | S4 (≥85% per app) + S5 + semantics half of S8 |
| F4 | Canvas gesture widget tests (markup + signature) + Playwright 22 edges on FT- tenant | S6 + S7 |
| F5 | Accessibility: automated semantics + contrast tokens; documented NVDA/VoiceOver passes | S8 |
| F6 | Clean-install job, delivery success path, load (5 endpoints, 50 VU × 60 s), resilience script | S9 + S10 + S11 |
| F7 | 20× flake hunt, i18n screenshot pass, certificate | S12 + S13; tag `v1.0.0-fulltest` only if S1–S13 all pass simultaneously |

## Rules (from the brief)

- No coverage gaming: no transitive-call padding, no assert-non-null padding, no excluding production code from instrumentation. Genuinely untestable code (Flyway data migrations, dev seeders) stays in the denominator unless a written justification here removes it — migrations/seed are *executed* by every boot, so they are measured as covered-by-boot and excluded only from per-package 50% floors with justification below.
- Every gate fails the build. A number in a report is not a gate.
- Flaky = broken: root-cause fix, never a retry.
- Push CI < 30 min; load/mutation/20× flake run nightly (`.github/workflows/nightly.yml`).
- Every wave records before/after in `COVERAGE.md` / `MUTATION.md`. Floors only move up.

## Denominator notes (S1)

- `db/migration` (93 Flyway migrations, ~722 lines): executed on every boot in CI/local; branch coverage of data-migration SQL is not meaningful. Counted in bundle totals, excluded from the per-package 50% floor with this justification.
- `com.truereport.seed` (dev seeders): executed by boot-twice in CI; same treatment for the per-package floor.
- Everything else is in scope for the 50% package floor.
