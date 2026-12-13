# FULLTEST — progress

Updated per committed wave. Numbers live in `COVERAGE.md` / `MUTATION.md`.

## F1 — Instrument and ratchet ✅ (2026-12-14)

- JaCoCo `check` execution in `server/pom.xml` (test phase): bundle LINE ≥45% / BRANCH ≥30% floors (measured baseline 47.0/32.1 — floors sit just below, ratchet only rises).
- PIT profile (`-Pmutation`, nightly only) scoped to delivery/identity/shared.error/shared.security; `server/pitest.config.xml` thresholds 60% mutation / 45% coverage.
- Flutter gate `tools/ci/flutter_coverage_gate.py`: floors technician 79 / workshop 76 / platform 80 (measured 81.7 / 77.7 / 82.3) toward S4 85%.
- CI: `ci.yml` gains coverage-gate + JaCoCo summary steps (both jobs publish numbers to the step summary); new `nightly.yml` (flake hunt 20× server suite; PIT mutation with report upload; both fail the job on red).
- Baseline recorded in `COVERAGE.md`; plan + denominator justifications in `PLAN.md`.

Next: F2 (server domain tests by risk order, starting auth/session/lockout + tenant authorization).
