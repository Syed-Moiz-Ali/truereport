# TPL7-01 - Templates cleanup and full QA readiness

- Card: TPL7-01 (TPL7), spec `docs/enterprise-plan/templates-redesign.md` (§N acceptance, §L tests)
- Branch: `feat/tpl7-01-cleanup-qa`, off `main@c06393b1` (TPL6-01)
- Date: 2026-12-19
- Scope: cleanup by consumer grep only, QA matrix mapping, missing tests only. No schema
  change, no endpoint added or removed, no behaviour change.
- Method: `TPL0-AUDIT.md` ground truth, then per-symbol consumer counts over the whole
  repository (`Select-String` word-boundary counts, generated/bridge files included for
  Dart except the defining file). A file/symbol is removed only when its count outside
  its own definition is zero. The supplied T1-T11 audit and the founder brief §25 are
  still not in the repo (TPL0-AUDIT §1), so the §N acceptance rows are mapped instead.

## 1. Cleanup kill list (consumer grep per removal)

Scope searched: `client/` (every `.dart`, generated code included) and `server/src`
(every `.java`, tests included).

### Deleted (zero consumers)

| Path | Symbol | Grep count | Why it is dead |
|---|---|---|---|
| `server/src/main/java/com/truereport/templates/WorkshopTemplateService.java` | `previewForOrg` | 1 occurrence = the declaration, 0 callers | Added with the ORG scope in TPL2-01 (`git log -S` = 81c6457f). The org surface (`OrgTemplateController`) exposes `versionViewForOrg`, never preview; the workshop preview keeps its own caller. |
| `server/src/main/java/com/truereport/templates/config/PlatformTemplateService.java` | `nullSafe` | 1 occurrence = the declaration, 0 callers | Private helper; every caller uses `isBlank`/`trimToNull` instead. |
| `server/src/main/java/com/truereport/reports/ReportViewMapper.java` | `blankIfNull` | 1 occurrence = the declaration, 0 callers | Private helper left by an earlier refactor. |
| `client/packages/template_editor/lib/src/editor_controller.dart` | `TemplateEditorController.setCategories` | 0 references in `client/` outside the declaration (package tests included) | TPL3-01 extraction leftover; both apps use `hydrateCategories`/`setItems`. |

No whole file was deleted: every template-related file still has at least one importer
(`templates_page`, `template_builder_page`, `template_diff`, `template_stage_section`,
`template_editor_mapping`, `templates_tab`, `template_builder_panes`,
`template_builder_mapping`, `template_version_view_page`, the four `template_editor`
sources and its two test files - each counted ≥ 1 import/reference).

### Kept with evidence (still consumed)

- All 23 template `ApiEndpoints` getters/methods (`workshopAvailableTemplates` ...
  `retireMasterTemplate`) - each is called by an API wrapper (`admin_api`,
  `technician_api`, `platform_config_api`).
- Template models and providers in both apps: `TemplateSummary`, `TemplateVersionSummary`,
  `TemplateCategoryView`, `TemplateItemView`, `TemplateVersionView`, `TemplateDetail`,
  `TemplateVersionOption`, `AvailableTemplate`, `JobTemplateItem`, `JobTemplateDetail`,
  `DashboardTemplateUsage`, `templatesProvider`, `templateDetailProvider`,
  `templateVersionOptionsProvider`, `templateVersionProvider`,
  `masterTemplatesProvider`, `masterTemplatesByStatusProvider`,
  `masterTemplateDetailProvider`, `masterTemplateVersionProvider` - each has live
  consumers (UI, router or HTTP tests).
- `TemplateScope`, `parseFieldTranslationMap`, `resolveFieldTranslation`,
  `standardServiceTypes`, `standardVehicleTypes` (`domain/template_contracts.dart`).
- `TemplateEditorCategoryGroup` (return type of the consumed `groupItemsByCategory`),
  `TemplateEditorController.hydrate`/`isHydrated`/`includedCategoryIds` (consumed by the
  package's own tests).
- `platform_change_requests` and the legacy approve/reject endpoints - kept per TPL1-02
  (they serve pre-Q139 `PENDING_APPROVAL` rows; no table removal).

### Kept and listed (public API, zero in-repo callers)

Public store/mapper methods outside the TPL surface with exactly one occurrence
(their declaration) in `server/src`. They are not TPL leftovers, they predate the
initiative, and removing them is the owning module's call (they can be referenced by
unmerged branches or external tooling):

| Path | Symbol |
|---|---|
| `jobs/PlatformJobStore.java:195` | `findJobById` |
| `jobs/PlatformJobStore.java:1086` | `updateScorePreview` |
| `jobs/PlatformJobStore.java:1690` | `revokeLink` (also named in `docs/qa` EDGES/RESULTS notes) |
| `masterdata/config/PlatformContentStore.java:155` | `setCategoryStatus` |
| `masterdata/config/PlatformContentStore.java:265` | `activeCategoryVersion` |
| `reports/ReportViewMapper.java:332` | `adminPage` |
| `reports/ReportViewMapper.java:365` | `maskCustomerName` |
| `technician/TechnicianStore.java:706` | `assessmentById` |
| `templates/WorkshopTemplateService.java:641` | `requirePublishedVersionInfo` (published-only variant of `versionInfo`, pre-TPL 2026-11-03; candidate for the M1-12 pin remainder) |

Rule applied: a TPL-introduced public method and any private zero-caller helper are
deleted; a pre-TPL public method is kept and listed.

## 2. QA matrix (acceptance row -> test)

Every reference is `file:line` of the test method/declaration in the current tree.
Server paths are under `server/src/test/java/com/truereport/`; client paths under
`client/`.

| # | Acceptance row | Verdict | Evidence |
|---|---|---|---|
| 1 | Availability rule is one server predicate, tested per scope (PLATFORM/ORG/WORKSHOP) | COVERED | `templates/TemplateAvailabilityTest.java:44,54,68,79`; `templates/OrgTemplateOwnershipIntegrationTest.java:77` |
| 2 | Availability excludes draft/retired versions at consumption; retire blocks new jobs | COVERED | `jobs/TechnicianTemplatePinIntegrationTest.java:484` (toggle off, draft and retired absent); `templates/UnifiedTemplateWorkflowIntegrationTest.java:114` (retire -> create rejected, `:298-303`) |
| 3 | Cross-tenant template id is a neutral 404 | COVERED | `templates/TemplateAvailabilityTest.java:94`; `jobs/TechnicianTemplatePinIntegrationTest.java:533`; `templates/TemplateCloneProvenanceIntegrationTest.java:120,163`; `jobs/WorkshopJobAdminCoverageTest.java:262`; `jobs/TechnicianJobCreateHttpTest.java:541` |
| 4 | Organisation/workshop ownership columns and backfill | COVERED | `templates/config/TemplateOrganisationOwnershipMigrationTest.java:125`; `templates/OrgTemplateOwnershipIntegrationTest.java:77` |
| 5 | Governance matrix (Q139): OWNER direct publish, BILLING/SUPPORT never, ORG roles, branch admin, technician never, null denied | COVERED | `templates/TemplatePublishGovernanceTest.java:38,47,61,73,91,108`; `templates/config/PlatformTemplateServiceTest.java:253,284` |
| 6 | Legacy maker-checker path for pre-Q139 rows stays intact | COVERED | `templates/config/PlatformTemplateServiceBranchesTest.java:329,349`; `templates/config/PlatformTemplateServiceTest.java:151`; `identity/PlatformAdminApprovalTest.java:117` |
| 7 | Shared editor: one core implementation consumed by both apps | COVERED | `template_editor/test/editor_controller_test.dart:42-356` (22 tests); `template_editor/test/version_view_test.dart:40,54`; platform `test/checklist/template_editor_mapping_test.dart:58`; workshop `test/template_models_and_builder_test.dart:217`; goldens platform `test/checklist/templates_shots_test.dart:272,284,297`, workshop `test/templates/builder_shots_test.dart:312,323,369` |
| 8 | Shared editor stage UI (add/rename/assign/reorder/remove/prerequisite/read-only) | COVERED | platform `test/checklist/template_stage_section_test.dart:59,117,139`; `template_editor/test/editor_controller_test.dart:285-356` |
| 9 | Platform publish validates eligibility + inclusion + translations + counts (workshop parity) | COVERED | `templates/config/PlatformTemplateServiceTest.java:182,200,230,295,321`; `templates/config/PlatformTemplateServiceBranchesTest.java:259,272,280,298`; `templates/config/TemplateItemEligibilityTest.java:21,33,43,51` |
| 10 | Workshop publish keeps its item-eligibility guard | COVERED | `templates/WorkshopTemplatesHttpCoverageTest.java:150` (retired item 422 at `:185`) |
| 11 | Usage info and status filter span both axes | COVERED | `templates/TemplateUsageAndStatusFilterIntegrationTest.java:66`; `templates/config/TemplateRepositoryTest.java:230,251`; `templates/config/PlatformTemplateServiceTest.java:100,118` |
| 12 | Stage validator: optional, normalises, duplicates, DAG, cycles, completeness, unsatisfiable at publish | COVERED | `templates/TemplateStageValidatorTest.java:34,40,55,64,73,81,95,103,117,125,138,150,171` |
| 13 | Stage serving, migration/cascade and pin freeze | COVERED | `templates/TemplateStageIntegrationTest.java:101`; `templates/config/TemplateStageMigrationTest.java:117,178`; `templates/config/StagePrerequisiteMigrationTest.java:109`; `jobs/TechnicianTemplatePinIntegrationTest.java:410` |
| 14 | Road-test blocked: recorded reason required, never shown as passed, prerequisite gates | COVERED | `templates/RoadTestSafetyIntegrationTest.java:116`; technician `test/inspection/stage_block_rules_test.dart:25,84`; technician `test/inspection/item_sheet_test.dart:2671` |
| 15 | Clone into permitted scope, provenance recorded, clone independent, cross-tenant denied | COVERED | `templates/TemplateCloneProvenanceIntegrationTest.java:79,120,130,163,174`; `templates/config/TemplateCloneProvenanceMigrationTest.java:97` |
| 16 | Report stage fixtures: pinned stages in the snapshot, blocked != passed, 4 languages, byte-identical after edits | COVERED | `reports/StagedReportIntegrationTest.java:333` |
| 17 | Inclusion is one model: execution content = included items/categories | COVERED (ADDED) | `jobs/TechnicianTemplatePinIntegrationTest.java:576` (NEW - excluded category is never execution content and never enters the pin); `templates/config/TemplateRepositoryTest.java:484`; `templates/config/PlatformTemplateServiceTest.java:295` |
| 18 | Snapshot immutability verified with M1-12 | PARTIAL | `jobs/TechnicianTemplatePinIntegrationTest.java:319`; `templates/UnifiedTemplateWorkflowIntegrationTest.java:114`; `jobs/JobSecurityIntegrationTest.java:337`. M1-12 remainder is not covered - see §3. |
| 19 | Retirement impact shown, historical versions intact | PARTIAL | usage served `templates/TemplateUsageAndStatusFilterIntegrationTest.java:66`; retire lifecycle `templates/WorkshopTemplatesHttpCoverageTest.java:150`, `templates/config/PlatformTemplateServiceTest.java:344`, workshop `test/templates/builder_test.dart:525`. No client usage badge; no retire-in-use guard - see §3. |
| 20 | Self-service only manager-enabled versions, assigned branch only | COVERED | `jobs/TechnicianTemplatePinIntegrationTest.java:484`; `templates/config/TemplateSelfServiceMigrationTest.java:108`; platform `test/checklist/templates_test.dart:692` |
| 21 | Concurrency: version-based conflicts on draft save (§J) | GAP | No optimistic version check exists on the draft-save path (`WorkshopTemplateService.saveDraft`/`TemplateRepository` replace rows without a `WHERE version = ?`), so there is nothing to test yet. Reported, not fixed (QA card). |
| 22 | No duplicate cards with M/L/O/C/JC/T/R | N/A | Documentation row: the cross-references are listed in `templates-redesign.md` §O; nothing executable. |
| 23 | All brief §25 test rows pass | BLOCKED | The founder brief and the T1-T11 audit are not in the repo or its history (`TPL0-AUDIT.md` §1: NOT VERIFIABLE). This matrix maps the repo-side rows instead. |

### Totals

23 rows: **18 COVERED** (17 by existing suites, 1 added), **2 PARTIAL** (M1-12
remainder, retirement-impact UI), **1 GAP** (draft-save concurrency), **1 N/A**
(duplicate-card cross-refs), **1 BLOCKED** (brief §25 source unavailable).

Tests added: 1 (`TechnicianTemplatePinIntegrationTest.checklistServesExactlyTheIncludedCategoriesAndItems`,
hermetic, rolled back). Every other row was already covered; no golden was changed.

## 3. Residual risks (carried, not fixed here)

1. **R1-01 remainder (BLOCKS part of TPL6-01).** The Reports initiative is still at
   `R1-01` (`reports-documents-redesign.md:95`); there is no single-primary
   document-generation fixture (one generation per snapshot, PRIMARY type/code).
   TPL6-01's stage-display fixtures run against today's multi-type stack; the R1-01
   rows stay blocked until that card lands.
2. **M1-12 pin guarantees (reported by TPL5-01, not done).** Today the pin is lazy
   (first checklist read, `TechnicianInspectionService.loadChecklist`), a save before
   that read validates against live config, translations for non-default languages
   are re-resolved live, a legacy/corrupt pin falls back to live config with the stored
   hash, and category weight is read live at scoring. M1-12 is not defined as a card in
   `PROGRESS.md`; the verified half is in `TechnicianTemplatePinIntegrationTest`.
3. **Q139-Q143 decision status.** Q139: decided and implemented in TPL1-02
   (`TemplatePublishGovernance`, change-request tables kept). Q140 (offline jobs on
   retired templates): still open; documented default = keep an existing pinned job,
   block new ones (`TemplateAvailability`). Q141 (stages in the pilot): still open;
   the documented default was ordered categories, but stages were implemented
   (TPL4-01/02) and are available. Q142 (AREA_MANAGER template edit): default
   read-only is implemented and tested. Q143 (`job.scope/service_type` mapping):
   still open - TPL0-01 had no T evidence, nothing changed.
4. **Editor divergence by design.** The editing rules are shared
   (`template_editor`), but the two app shells stay different (Control Room vs Bench
   chrome) and so do the API payload shapes (platform replaces categories+items of
   included rows; workshop saves a draft with all categories + selected items). This
   is intended, not a defect to deduplicate later.
5. **No retire-in-use guard.** Retirement is allowed while active jobs exist
   (TPL3-02 reported it); `TemplateAvailability` blocks new jobs afterwards and
   historical versions are never deleted. The served `usage` info has no client badge
   yet (`inUse` is informational for the impact card).
6. **Availability unit test covers ownership only.** The version-axis rule
   (ACTIVE + current PUBLISHED) lives in the SQL fragment and is covered by the
   integration rows (#2, #13, #20), not by `TemplateAvailabilityTest`'s Java twin.
7. **Draft-save concurrency (§J row 21)** is not implemented.

## 4. Rollback notes

- TPL7-01 adds no migration and no endpoint. Rollback = revert one commit
  (`TPL7-01: templates cleanup and full QA readiness`): the four removed symbols and
  the one added test are code-only, and the readiness document is inert.
- The cleanup deletions have no schema or API impact. If a hidden consumer of one of
  the deleted symbols appears on another branch, restore from git - the symbols were
  `previewForOrg`, `nullSafe`, `blankIfNull`, `setCategories`.
- Earlier TPL cards' rollback notes stand (nullable columns, feature toggles, no
  destructive migration before TPL7 - and none here).

## 5. Verification

- `flutter analyze --fatal-infos` (client workspace): No issues found.
- Flutter suites: platform 567/567, workshop 483/483, technician 700/700,
  `template_editor` 27/27, `l10n` 47/47 - all passed.
- `mvn -B verify` with `server/.env.local` loaded: 1303 run / 1 failure / 1 error /
  36 skipped = the documented shared-DB pollution set
  (`ContentReviewBackfillCoverageTest.reviewQueueSummaryAndActions`,
  `EntitlementEnforcementIntegrationTest.jobMeterIncrementsWithTheCreateAndNotWithARejectedOne`)
  -> **1301 run / 0 failures / 0 errors / 36 skipped excluding those two**;
  `TechnicianTemplatePinIntegrationTest` 5/5 inside it; `mvn jacoco:check@check`
  all coverage checks met.
- `npm run gate`: PASS 0.
