# COVERAGE — AUDIT.2 Wave A baseline

Measured locally 2026-12-13 on clean tree (mvn test with JaCoCo 0.8.13; flutter test --coverage per app). CI uploads added to .github/workflows/ci.yml (jacoco-report + flutter-coverage artifacts).

## Server (JaCoCo, bundle TrueReport Server — 721 classes)

- LINE: 7643/19167 = **39.9%**
- BRANCH: 2167/8449 = **25.6%**
- METHOD: 1492/3871 = **38.5%**
- CLASS: 428/721 = **59.4%**

### Lowest-covered packages (LINE %)

| Package | Line % | Covered | Missed | Branch cov/miss |
|---|---|---|---|---|
| `com/truereport/dev` | 0.0% | 0 | 96 | 0/32 |
| `com/truereport/inspections` | 3.1% | 7 | 222 | 0/22 |
| `com/truereport/seed` | 3.8% | 16 | 404 | 2/89 |
| `db/migration` | 5.4% | 41 | 722 | 2/288 |
| `com/truereport/governance` | 6.1% | 13 | 201 | 0/121 |
| `com/truereport/reference/api` | 8.5% | 5 | 54 | 0/4 |
| `com/truereport/reports/api` | 9.2% | 8 | 79 | 0/22 |
| `com/truereport/masterdata/api` | 10.2% | 6 | 53 | 0/0 |
| `com/truereport/masterdata` | 10.3% | 61 | 529 | 1/208 |
| `com/truereport/masterdata/config` | 11.4% | 131 | 1021 | 15/547 |
| `com/truereport/documents` | 12.4% | 18 | 127 | 0/70 |
| `com/truereport/shared/storage` | 13.1% | 42 | 279 | 7/133 |
| `com/truereport/localization/api` | 16.5% | 35 | 177 | 0/60 |
| `com/truereport/media/api` | 17.4% | 4 | 19 | 0/0 |
| `com/truereport/localization` | 18.6% | 224 | 980 | 75/592 |
| `com/truereport/shared/i18n` | 22.7% | 425 | 1445 | 135/942 |
| `com/truereport/delivery` | 25.9% | 143 | 410 | 30/236 |
| `com/truereport/identity/api` | 26.1% | 29 | 82 | 0/18 |
| `com/truereport/uimessages/api` | 27.3% | 3 | 8 | 0/0 |
| `com/truereport/media` | 28.9% | 69 | 170 | 51/139 |

### Controllers (classes ending Controller, LINE %)

| Controller class | Line % | Covered | Missed |
|---|---|---|---|
| `com/truereport/reports/api/PublicReportController` | 6.1% | 4 | 62 |
| `com/truereport/reference/api/ReferenceController` | 9.6% | 5 | 47 |
| `com/truereport/jobs/api/WorkshopJobAdminController` | 10.3% | 7 | 61 |
| `com/truereport/masterdata/api/MasterContentController` | 10.3% | 4 | 35 |
| `com/truereport/localization/api/PlatformContentTranslationController` | 11.6% | 8 | 61 |
| `com/truereport/identity/api/AuthController` | 18.5% | 5 | 22 |
| `com/truereport/templates/config/PlatformTemplateController` | 19.0% | 4 | 17 |
| `com/truereport/masterdata/config/PlatformMasterConfigController` | 20.8% | 5 | 19 |
| `com/truereport/identity/api/PlatformHierarchyController` | 22.0% | 9 | 32 |
| `com/truereport/templates/api/WorkshopTemplateController` | 22.2% | 4 | 14 |
| `com/truereport/media/api/VehiclePhotoController` | 22.2% | 4 | 14 |
| `com/truereport/localization/api/PlatformLanguageController` | 22.2% | 8 | 28 |
| `com/truereport/localization/api/TranslationGlossaryController` | 23.1% | 3 | 10 |
| `com/truereport/masterdata/config/PlatformOptionSetController` | 23.5% | 4 | 13 |
| `com/truereport/reports/api/WorkshopReportController` | 25.0% | 4 | 12 |
| `com/truereport/governance/PlatformGovernanceController` | 25.0% | 4 | 12 |
| `com/truereport/localization/api/PlatformWorkshopController` | 30.8% | 4 | 9 |
| `com/truereport/documents/PlatformDocumentTypeController` | 33.3% | 4 | 8 |
| `com/truereport/identity/api/StaffController` | 36.8% | 7 | 12 |
| `com/truereport/uimessages/api/UiMessageController` | 37.5% | 3 | 5 |
| `com/truereport/technician/api/TechnicianInspectionController` | 44.4% | 16 | 20 |
| `com/truereport/localization/api/I18nController` | 44.4% | 4 | 5 |
| `com/truereport/templates/api/WorkshopMasterController` | 50.0% | 3 | 3 |
| `com/truereport/delivery/api/WorkshopDeliveryController` | 50.0% | 4 | 4 |
| `com/truereport/jobs/api/WorkshopJobController` | 57.1% | 4 | 3 |
| `com/truereport/delivery/api/DeliveryChannelsController` | 57.1% | 4 | 3 |
| `com/truereport/delivery/api/DeliveryWebhookController` | 60.0% | 3 | 2 |
| `com/truereport/tenancy/api/WorkshopController` | 66.7% | 4 | 2 |
| `com/truereport/tenancy/api/PlatformController` | 71.4% | 5 | 2 |
| `com/truereport/seed/PlatformSeedController` | 75.0% | 3 | 1 |
| `com/truereport/localization/api/PlatformDashboardController` | 75.0% | 3 | 1 |
| `com/truereport/localization/api/PlatformOverviewController` | 75.0% | 3 | 1 |
| `com/truereport/delivery/api/PlatformDeliveryController` | 80.0% | 4 | 1 |
| `com/truereport/technician/api/TechnicianNotificationController` | 100.0% | 7 | 0 |

- Controllers parsed: 34; lowest: com/truereport/reports/api/PublicReportController 6.1% (if any). Full detail: server/target/site/jacoco (html+xml in CI artifacts).
## Flutter (lcov DA lines, lib/ only)

- **platform_admin_app**: 13214/16135 = **81.9%** (61 lib files)
  Lowest files: platform_shell.dart 0%; manual_translation_models.dart 0%; platform_api.dart 0%; platform_identity_strip.dart 1%; platform_config_api.dart 5%; platform_theme.dart 15%
- **workshop_admin_app**: 8911/11474 = **77.7%** (52 lib files)
  Lowest files: assign_sheet.dart 0%; job_widgets.dart 0%; job_reason_sheet.dart 0%; reschedule_sheet.dart 0%; review_video_dialog.dart 0%; jobs_queue_actions.dart 4%
- **technician_app**: 8569/10681 = **80.2%** (115 lib files)
  Lowest files: sync_service.dart 6%; evidence_upload_queue.dart 13%; item_evidence_actions.dart 13%; technician_api.dart 15%; clean_shared.dart 28%
