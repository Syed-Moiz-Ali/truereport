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
- Next batches: documents, localization dashboard/overview/content-units, reports snapshot/generation/public paths, uimessages, LibreTranslate + S3 unit tests (mock HTTP/S3), TOTP service branches, jobs legacy services, identity remaining (StaffService).
- Later F2 batches (see `COVERAGE.md` wave log for every commit): reference guards, shared unit batch, hierarchy mutation kills, audit-probe determinism, LIVE-language pinning + reviewed probes, determinism fixes, backlog/upsert, workshop Flutter models + HttpAdminApi, tenancy/masterdata entity lifecycles, PiiCrypto/registry-writer/publisher, storage guards, worker branches, LocalizationService, backlog per-entity, option-set service + repository, ItemConfigRepository, PlatformTemplateService, TemplateRepository, ContentTranslationStore, ReferenceService branches.
- Measure 4: **82.1% / 64.0%**, floors 0.80/0.62.
- Measure 5 (clean 593-test run): **85.2% / 68.1%**, floors 0.83/0.66; every non-exception package ≥50% (S1 met).

## F3–F7 artifacts (2026-12-14)

- **S3:** `tools/qa/s3_negative_matrix.py` over 269 live ops; all mismatches classified in `E2E.md`.
- **S4:** all three Flutter apps pushed to ≥85% (`platform_api_http_test`, `platform_models_coverage_test`, technician `inspection_models_coverage_test`, `technician_api_http_test`, workshop `admin_api_http_test`, `models_parse_coverage_test`); floors 85/86/85.
- **S5:** `STATE_MATRIX.md` audit of routes × states from goldens/tests.
- **S6:** signature partial-state submit gate pinned; gesture evidence in `E2E.md`.
- **S8:** sign-in semantics tests per app; `A11Y.md` (one open contrast blocker).
- **S9–S11:** `tools/qa/s9_clean_install.py`, `load_probe.py`, `s11_resilience.py`; `LOAD.md`; two S10 defects fixed (`6781f3ad`, `d76d853b`).
- **S12:** x20 hunt caught a real flake; root-caused and fixed (`bec697da`); re-run in progress.
- **S13:** `I18N.md` bundle/screenshot audit.
- **Certificate:** `CERTIFICATE.md` scoreboard (tag not applied: S2/S7/S8/S12/S13 not all green).
