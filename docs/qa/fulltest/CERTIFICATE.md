# FULLTEST certificate — S1–S13 scoreboard

Updated 2026-12-14. Tag `v1.0.0-fulltest` is applied **only** when every
criterion passes simultaneously; see "Verdict" below.

| # | Criterion | Bar | Measured | Status | Evidence |
|---|---|---|---|---|---|
| S1 | Server line/branch coverage | ≥80% / ≥65%, no package <50% | **85.2% / 68.1%** (593 tests); no non-exception package <50% | **PASS** | `COVERAGE.md` measure 5; JaCoCo gate in `server/pom.xml` (floors 0.83/0.66) |
| S2 | Mutation score | ≥60% | gate scope (delivery+shared+identity) **63.9%** in nightlies; 9 measured scopes combined **75.2%** (reference 71, uimessages 72, templates 76, masterdata 70, tenancy 73, docs/media/gov/insp 65, jobs.api 93, localization 57.3); `jobs` (beyond api)/`technician`/`reports` documented exclusions (minion TIMED_OUT/MEMORY_ERROR even at 4 GB heap), `dev`/`seed`/`db.migration` denominator exceptions | **PARTIAL** | `MUTATION.md`; PIT nightly workflow |
| S3 | Every operation: happy/401/403/unknown-id/malformed/pagination | all 269 ops | happy: 593-test suite; negative matrix over **269 ops** with every mismatch classified | **PASS** | `E2E.md`; `evidence/fulltest/s3-negative-matrix.json`; `tools/qa/s3_negative_matrix.py` |
| S4 | Flutter lib coverage per app | ≥85% | technician **85.9%**, workshop **87.2%**, platform **87.3%** | **PASS** | `COVERAGE.md`; `tools/ci/flutter_coverage_gate.py` (floors 85/86/85) |
| S5 | Per-screen state matrix | every route | `STATE_MATRIX.md`: L/E/Err/RTL/200% evidenced per screen; 3 golden-only gaps widget-covered | **PASS** | `STATE_MATRIX.md` |
| S6 | Canvas gesture tests | markup + signature | draw/undo/clear, tools, partial-state submit gate, save payloads, ≥48px targets | **PASS** | `E2E.md` §S6; `photo_markup_test.dart`, `signature_screen_test.dart` |
| S7 | 22 FULLFLOW edges E2E | 22 edges | API-level edges from FULLFLOW.1 (20 pass, 2 fail/partial recorded); Playwright harness **10/10 browser checks pass** (3 app shells boot with zero page errors, public-report dead ends, pre-auth catalogs, liveness); in-app `integration_test` harness (F5b/F5b.2) drives all three apps against the real local API with real gestures - technician: UI sign-in, bay, job board, item sheet, fake-picker evidence upload and the summary gate; workshop: sign-in, FT- job record/review/publish gates; platform: sign-in, pending-approval inbox (empty state), audit log as both admins; **executed edges 1/22 strict**, **7/22 with at least one half executed** (E1-E3, E8, E14, E17, E22). Remaining edges blocked by video capture (server requires >=1 video; web picker undrivable) and the missing pending-approval fixture; nightly job `integration-edges` added (not yet run on CI); per-edge method/status in `E2E.md` | **PARTIAL** | `EDGES.md` (demo-2026-12); `E2E.md` §S7 |
| S8 | Accessibility | automated + manual NVDA/VoiceOver | automated half: sign-in semantics EN/AR per app green; **dynamic counters are now live regions** (F5a: direct `liveRegion: true` 2 → 5 = 2 pre-existing + 3 kit helpers, 27 counter call sites) with widget tests per app; **all 28 colour pairs the product uses pass AA** (contrast gate in CI); two below-AA tokens are unused and guarded (primaryLarge 3.77:1, gallery emerald 2.54:1). Human half: the two NVDA/VoiceOver sessions are still open - see `SR-CHECKLIST.md` | **PARTIAL** | `A11Y.md`; `SR-CHECKLIST.md` |
| S9 | Clean-install CI | fresh DB boot | fresh DB migrate+seed and reboot both UP with seeded login 200 | **PASS** | `LOAD.md` §S9; `evidence/fulltest/s9-clean-install.json` |
| S10 | Load: 5 endpoints, 50 VU × 60 s, p95 < 500 ms, 0 errors | all 5 | all 5 endpoints **p95 < 500 ms, 0 errors** (after two S10 defect fixes) | **PASS** | `LOAD.md` §S10; `evidence/fulltest/s10-load.json` |
| S11 | Resilience | recorded behaviour | provider-down: retried to FAILED, liveness stayed UP, aggregate health correctly DOWN; restart: healthy, login 200, job persisted | **PASS** | `LOAD.md` §S11; `evidence/fulltest/s11-resilience.json` |
| S12 | Zero flakes | 20 consecutive runs | **20/20 runs green** in the final hunt (after fixing three real flakes it caught: retention ambient fixture, review-queue paging + leaked rows, masterdata gate arming); PIT gate job also green in the same run | **PASS** | `.github/workflows/nightly.yml` run 49241324693 (flake hunt 55m52s + PIT 34m38s) |
| S13 | i18n EN/AR/ES/FR screenshots, no stray English | pass | 4-language goldens for platform key surfaces + RTL everywhere; **technician ES/FR bundles now cover every EN key** (259/261 translated); remaining gaps: technician AR 14 keys, platform_admin AR 8 / ES-FR 17, workshop AR identical-EN share; UI-format findings (FR bay mixed language, AR progress order) open | **PARTIAL** | `I18N.md` |

## Defects this wave found and fixed (each pinned by a test)

- `PlatformOverviewService` full audit-table scan per request → `LIMIT 8`
  (`6781f3ad`).
- `TranslationBacklogService` per-item overlay queries → batched load
  (`d76d853b`).
- `RetentionServiceCoverageTest` ambient `report_versions LIMIT 1` →
  own fixture (`35d30ed7`).
- `TranslationPublishAggregationTest` assumed page 0 of a shared queue +
  `MasterdataConfigCoverageTest` leaked CATEGORY translation rows →
  paged assertion + cleanup (`bec697da`).
- `MasterdataConfigCoverageTest` (nightly run 18): per-class shared fixture
  codes collided after a failed cleanup, and an ignored publish surfaced as
  a bare 500 → per-creation unique codes + asserted publish (`2dcbb9b9`).
- `MasterdataConfigCoverageTest` (nightly run 12): the asserted publish
  exposed the safety-critical overlay gate arming on a long-lived DB →
  non-default languages pinned inactive for the class and restored
  (`3ed249e7`).
- Earlier F2 fixes: `AuditService.recordAuth` REQUIRES_NEW (`23a465b7`),
  merged audit non-UUID ids (`c10f789c`), `EvidenceDerivative.exif_stripped`
  (`706a4193`), evidence poster key collision (`f2d5eaac`),
  `WorkshopTemplateService.versionInfo` rollback-only (`982a6fa5`).

## Verdict

**Not yet certified.** S1, S3–S6 and S9–S12 pass; S2, S7, S8 and S13 are
partial. The tag stays unapplied until all thirteen pass in one state.
