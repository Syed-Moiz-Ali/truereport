# FULLTEST — coverage baseline and ratchet log

Measured 2026-12-14 (local full suites; CI numbers are the enforced gates).

## Server (JaCoCo, `mvn -B test` → `target/site/jacoco/jacoco.xml`)

| Metric | Baseline (F1) | Gate floor (F1) | S1 target |
|---|---|---|---|
| Bundle line | **47.0%** (9257 / 19676) | 45% | 80% |
| Bundle branch | **32.1%** (2781 / 8668) | 30% | 65% |

Gate: `jacoco:check` bound to the `test` phase in `server/pom.xml` (fails `mvn test` on any drop). Floors raise per wave; never lower.

### Packages below 50% line (F1 baseline, lowest first)

| Package | Line | Branch | Missed lines |
|---|---|---|---|
| com.truereport.inspections | 3.1% | 0.0% | 222 |
| com.truereport.seed *(denominator note, PLAN.md)* | 3.8% | 2.2% | 404 |
| db.migration *(denominator note, PLAN.md)* | 5.4% | 0.7% | 722 |
| com.truereport.governance | 6.1% | 0.0% | 201 |
| com.truereport.reference.api | 8.5% | 0.0% | 54 |
| com.truereport.documents | 12.4% | 0.0% | 127 |
| com.truereport.shared.storage | 13.1% | 5.0% | 279 |
| com.truereport.media.api | 17.4% | 100% | 19 |
| com.truereport.masterdata.config | 25.6% | 10.7% | 857 |
| com.truereport.localization | 26.4% | 19.8% | 888 |
| com.truereport.media | 28.9% | 26.8% | 170 |
| com.truereport.masterdata | 29.4% | 28.1% | 426 |
| com.truereport.jobs.api | 31.3% | 0.0% | 90 |
| com.truereport.uimessages | 32.6% | 24.0% | 390 |
| com.truereport.identity | 33.4% | 19.0% | 675 |
| com.truereport.identity.api | 33.6% | 0.0% | 81 |
| com.truereport.localization.api | 35.3% | 13.3% | 139 |
| com.truereport.shared.retention | 39.4% | 43.8% | 20 |
| com.truereport.reference | 42.0% | 6.2% | 415 |
| com.truereport.shared.i18n | 43.4% | 28.4% | 1114 |
| com.truereport.delivery | 44.5% | 31.1% | 322 |

### Top uncovered classes (F2 worklist)

| Class | Line % | Missed |
|---|---|---|
| jobs.WorkshopJobAdminService | 67.3% | 527 |
| seed.DefaultChecklistSeeder *(denominator note)* | 2.9% | 396 |
| technician.TechnicianInspectionService | 76.0% | 291 |
| reports.ReportService | 9.1% | 281 |
| reference.ReferenceService | 3.7% | 258 |
| localization.TranslationBacklogService | 4.2% | 249 |
| identity.HierarchyService | 34.2% | 235 |
| masterdata.config.ContentLocalizer | 3.8% | 229 |
| masterdata.MasterContentService | 38.7% | 220 |
| governance.GovernanceService | 4.7% | 182 |
| shared.storage.FileSystemObjectStorage | 0.0% | 162 |
| identity.AuthService | 31.2% | 159 |
| localization.PlatformDashboardService | 2.6% | 147 |
| reports.ReportSnapshotBuilder | 2.7% | 145 |
| shared.i18n.ContentTranslationWorker | 43.9% | 128 |
| identity.PlatformAuditService | 3.8% | 127 |
| delivery.DeliveryService | 52.7% | 121 |
| media.VehiclePhotoService | 7.2% | 116 |

- **F2 measure 3 addendum (2026-12-14):** server 78.9%/60.9% at floors 0.78/0.60; workshop Flutter 79.4% → **87.2%** after models-parse + HttpAdminApi fake-client tests (floor raised 76 → 86). Technician (81.7%) and platform (82.3%) still below the 85% S4 target.

## Flutter (lib/ line coverage, `flutter test --coverage`)

| App | Baseline (F1) | Gate floor (F1) | S4 target |
|---|---|---|---|
| technician_app | **81.7%** | 79% | 85% |
| workshop_admin_app | **77.7%** | 76% | 85% |
| platform_admin_app | **82.3%** | 80% | 85% |

Gate: `tools/ci/flutter_coverage_gate.py` in the CI flutter job (windows-latest, after tests). Floors raise per wave.

## Wave log

- **F1 (2026-12-14):** baselines above; JaCoCo `check` + Flutter gate wired into CI; nightly workflow added (mutation + 20× flake). No behaviour tests yet — floors are set just below measured values so CI starts green and can only ratchet up.
- **F2 batches (2026-12-14):** auth/session, hierarchy, storage, localizer, reference, reports service, workshop jobs admin, localization write path, translation worker/store, governance+media, inspections entities, delivery lifecycle/entities/webhooks/mutation-kills (PIT delivery 82%, delivery+shared.error/security 73%), workshop assign/reschedule sheets, masterdata item config + safety gate, platform audit, master content lifecycle/catalogues/guide images. Defect fixes pinned: failed-login audit TX (`23a465b7`), merged-audit non-UUID entity ids (`c10f789c`), worker-test glossary/CI parity (`98f33c80`).
- **F2 measure (2026-12-14, clean 266-test run):** bundle **65.1% line / 48.3% branch**; JaCoCo floors raised to 0.64/0.47. Excluding documented denominator packages (seed, db/migration) the rest is ≈69% line. Still below 50% line: `documents` (12.4%, 127 missed), `masterdata/api` (35.6%, DTOs), `dev` (36.6%), `localization/api` (48.8%).
- **F2 batches 2 (2026-12-14):** document types lifecycle (`794ecb02`, package now 97.2%), platform dashboard+overview read models with seeded scored job/audit rows (`a593b5e2`), content-units inventory (`0bdd8293`), LibreTranslate provider stub-HTTP contract (`898dc854`), TOTP RFC vectors (`f2891bcb`), S3 adapter stub-endpoint (`ddd90285`). CI run `49162319426` (glossary fix) fully green incl. Flutter.
- **F2 measure 2 (2026-12-14, clean 296-test run):** bundle **70.7% line / 52.9% branch**; floors raised to 0.69/0.51. Excluding denominator packages ≈75.2% line / 55.3% branch. Packages still <50% line: `uimessages/api` (DTOs, 8 missed), root `com.truereport` (2), `dev` (36.6%, 64), `media/api` (14), `shared/retention` (39.4%, 20), `templates/api` (19). Biggest missed classes next: TechnicianInspectionService 293, WorkshopJobAdminService 262, ReportService 156, ReportSnapshotBuilder 145, AuthService 96, UiMessageService 96.
- **F2 batches 3 (2026-12-14):** reports snapshot builder (`8f58901f`), generation poll (`f1d26e24` + defect fix `706a4193` EvidenceDerivative.exif_stripped), modern JPA report path (`d6df1a1b`), public report resolution (`2b1592ab`), uimessages API+catalog+writer (`c9117813`), admin TOTP lifecycle (`aaaff15d`), technician guards (`b559e320` + poster-key defect fix `f2d5eaac`), workshop job admin guards (`738adc81`), i18n protector/glossary/review/backfill (`c02617c3`, incl. surefire context-pool bounds after a local connection-exhaustion flake).
- **CI parity (2026-12-14):** fresh DBs seed only `en` LIVE and no REVIEWED es/fr/ar rows, so translation gates behaved differently in CI. Fixed by pinning es/fr/ar LIVE + reviewed-probe rows per class with restore (`76e12433`, `3ae7254f`), seeding a platform job before dashboard asserts, and JOIN-selecting the governance impact item. Verified locally by simulating the fresh-gate state (demoted REVIEWED rows + non-LIVE languages) — suite green both ways.
- **F2 measure 3 (2026-12-14, clean 366-test run):** bundle **78.9% line / 60.9% branch**; floors raised to 0.78/0.60. Excluding denominator packages ≈84.0% line / 63.6% branch. Packages still <50% line: seed + db/migration (documented denominator exceptions), root `com.truereport` (2 missed), `dev` (36.6%, 64), `media/api` (39.1%, 14), `shared/retention` (39.4%, 20), `templates/api` (45.7%, 19). Biggest remaining classes: WorkshopJobAdminService 161, TechnicianInspectionService 147, WorkshopTemplateService 95, WorkshopJobService 84, InspectionJob 78, ReferenceService 76.
- **F2 measure 4 (2026-12-14, clean 421-test run):** bundle **82.1% line / 64.0% branch** (16168/19683, 5549/8668); floors raised to 0.80/0.62. Excluding documented denominator packages (seed + db/migration, 1126 missed lines there): **87.1% line / 66.9% branch** (16111/18500, 5545/8287) — S1 line/branch bars met on the documented denominator; bundle branch incl. exceptions is the remaining gap to 65%. Every non-exception package is now ≥50% line (lowest: tenancy 61.9%). Biggest remaining missed classes: WorkshopJobAdminService 160, TechnicianInspectionService 147, ReferenceService 61, TemplateRepository 61, ReportViewMapper 52, ContentTranslationWorker 50, TranslationBacklogService 47, PlatformTemplateService 47, PlatformOptionSetService 46, ItemConfigRepository 46, MasterItemVersion 44 (10.2%), Invitation 28 (9.7%), GuideImage 25 (10.7%), MasterItemVersion/Invitation/GuideImage are entity-lifecycle quick wins next.
- **Flutter S4 addendum (2026-12-14):** technician **85.9%** after inspection-models + HttpTechnicianApi fake-client tests (floor 79 → 85, `36965035`); platform **87.3%** after config-models + PlatformConfigApi/HttpPlatformAdminApi fake-client tests (floor 80 → 85, `2a897d38`). Workshop already 87.2% (floor 86). All three apps ≥85% locally; CI gate is authoritative (floors in `tools/ci/flutter_coverage_gate.py`). CI-confirmed: technician 85 + workshop 86 in run `49196994045`, platform 85 in run `49197736942` (both success).
- **F2 batches 4 (2026-12-14):** tenancy/masterdata entity lifecycles (`b2249149`), PiiCrypto ring guards + LanguageRegistryWriter + ContentChangePublisher fan-out (`aaa23fed`), filesystem guard fault branches (`35914572`), ContentTranslationWorker branches — 429 pause, placeholder loss, TO_CANONICAL fan-out, retry exhaustion (`ad2eb7bb`), LocalizationService goLive/me/setMyLanguage (`110a88aa`), TranslationBacklogService per-entity resolution (`7f6a3cc2`), PlatformOptionSetService + OptionSetRepository (`7e3f25db`, `df2547ce`), ItemConfigRepository (`dec80d05`), PlatformTemplateService publish ladder (`b05c6811`), TemplateRepository (`34c3468b`), ContentTranslationStore survivors (`a32bc910`), ReferenceService branches (`1718dfb8`). S12 flake root-caused and fixed: RetentionServiceCoverageTest read ambient `report_versions LIMIT 1` on fresh CI DBs (run `49198384416`); now inserts its own fixture (`35d30ed7`).
- **F2 measure 5 (2026-12-14, clean 500-test run):** bundle **85.2% line / 68.1% branch** (16774/19683, 5901/8668) — S1 bars (80/65) met even including the denominator-exception packages; excluding them **90.4% / 71.2%**. Floors raised to 0.83/0.66. Every non-exception package ≥66.7% line (lowest: shared/idempotency 66.7%). templates/config now 97.9%. Remaining missed-line leaders: WorkshopJobAdminService 160, TechnicianInspectionService 147, ReportViewMapper 52, WorkshopTemplateService 40, ReferenceService 37 (dead-by-design replaceTransitions/syncAllowedNext arms documented in its branch test), PlatformJobStore 36, HierarchyService 33, ReportService 32, MasterContentService 29, ReferenceTaxonomy 28, DeliveryService 28, PublicReportController 27, ChromiumPdfRenderer 26, LegacyMasterContentSource 25, ReferenceSeeder 24.
