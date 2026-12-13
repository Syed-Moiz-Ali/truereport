# FULLTEST — progress

Updated per committed wave. Numbers live in `COVERAGE.md` / `MUTATION.md`.

## F1 — Instrument and ratchet ✅ (2026-12-14)

- JaCoCo `check` execution in `server/pom.xml` (test phase): bundle LINE ≥45% / BRANCH ≥30% floors (measured baseline 47.0/32.1 — floors sit just below, ratchet only rises).
- PIT profile (`-Pmutation`, nightly only) scoped to delivery/identity/shared.error/shared.security; `server/pitest.config.xml` thresholds 60% mutation / 45% coverage.
- Flutter gate `tools/ci/flutter_coverage_gate.py`: floors technician 79 / workshop 76 / platform 80 (measured 81.7 / 77.7 / 82.3) toward S4 85%.
- CI: `ci.yml` gains coverage-gate + JaCoCo summary steps (both jobs publish numbers to the step summary); new `nightly.yml` (flake hunt 20× server suite; PIT mutation with report upload; both fail the job on red).
- Baseline recorded in `COVERAGE.md`; plan + denominator justifications in `PLAN.md`.

Next: F2 (server domain tests by risk order, starting auth/session/lockout + tenant authorization).

## F2 — Server coverage drive (in progress, 2026-12-14)

- Batches landed (each committed + pushed, targeted suite green): auth/session+TOTP paths, hierarchy, filesystem storage, content localizer, reference data, report service, workshop job admin, localization (resolver/write guards/reviews), translation worker+store services, governance+media, inspections entities, delivery (lifecycle, entities/messages/registry/SMTP, HMAC webhooks), workshop assign/reschedule sheets, masterdata item config + safety publish gate, platform audit (query/paging/export/merged), master content (category/item guards, rules, publish blockers, catalogues, guide images).
- Product fixes pinned by tests: `AuditService.recordAuth` REQUIRES_NEW (`23a465b7`); `HierarchyService.platformAuditEvents` tolerates non-UUID entity ids (`c10f789c`).
- PIT: delivery scope 82% killed; widened delivery+shared.error+shared.security 73% (BUILD SUCCESS vs 60% threshold). `MUTATION.md` pending first write-up.
- CI note: runs for `cc2b6c8d`/`721e1ba6` failed on worker tests (seeded-glossary post-edit only present on fresh CI DBs) — fixed `98f33c80`; confirm green on next completed run.
- Measure 2026-12-14: **65.1% / 48.3%**, 266 tests, floors 0.64/0.47.
- Next batches: documents, localization dashboard/overview/content-units, reports snapshot/generation/public paths, uimessages, LibreTranslate + S3 unit tests (mock HTTP/S3), TOTP service, technician inspection service branches, jobs legacy services, identity remaining (StaffService).
