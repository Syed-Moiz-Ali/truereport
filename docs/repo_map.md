# Repo map
last_full_scan: 2026-11-30 · commit 4f7ccfb833043c6c8ae0d2d610a307ec4010b198 (re-verified; no commits since the 2026-11-27 scan; working tree has modified i18n/languages.json)
layout: `client/` Flutter workspace (SDK >=3.13.0 <4.0.0, Flutter 3.47.9 in CI) · `server/` Spring Boot 4.1.2 / Java 25 modular monolith · `deploy/` Docker Compose · `tools/` Node gates + Python venv · root `package.json` gates

## Apps
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| app | path | kind | dev port | platforms | notes |
|---|---|---|---|---|---|
| technician_app | client/apps/technician_app | flutter | 8145 (e2e web only) | android, ios, web | workspace member · v0.2.0+1 · 7 feature folders · 62 Dart files under lib/src/features |
| workshop_admin_app | client/apps/workshop_admin_app | flutter | ? | android, ios, web | workspace member · v0.2.0+1 · 8 feature folders · 108 Dart files under lib/src/features |
| platform_admin_app | client/apps/platform_admin_app | flutter-web | ? | web | workspace member · v0.1.0+1 · 12 feature folders · 61 Dart files under lib/src/features |
| ui_gallery | client/apps/ui_gallery | flutter-web | ? | web | workspace member · v0.1.0+1 · only lib/support, no feature folders |
| admin_app | client/apps/admin_app | empty dir | ? | none | 0 files, not a workspace member |

## Packages
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| package | path | version | consumed by |
|---|---|---|---|
| core | client/packages/core | 0.2.0 | api_client, auth, platform_admin_app, technician_app, workshop_admin_app |
| design_system | client/packages/design_system | 0.2.0 | auth, ui_gallery, platform_admin_app, technician_app, workshop_admin_app |
| l10n | client/packages/l10n | 0.2.0 | auth, ui_gallery, platform_admin_app, technician_app, workshop_admin_app |
| api_client | client/packages/api_client | 0.2.0 | auth, reference_data, platform_admin_app, technician_app, workshop_admin_app |
| reference_data | client/packages/reference_data | 0.1.0 | platform_admin_app, technician_app, workshop_admin_app |
| domain | client/packages/domain | 0.2.0 | auth, platform_admin_app, technician_app, workshop_admin_app |
| auth | client/packages/auth | 0.2.0 | platform_admin_app, technician_app, workshop_admin_app |

## Modules
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| app | features path | features | routes | api client | notes |
|---|---|---|---|---|---|
| technician_app | lib/src/features/* | auth, inspection, jobs, profile, review, shell, sync | technician_router.dart: 11 path entries, 1 redirect | api_client | routes: /signin, /sync, /sync/conflicts/:id, /jobs, /jobs/:id, /jobs/:id/items/:itemCode, /jobs/:id/summary, /jobs/:id/signature, /jobs/:id/completed, /profile, /unauthorized |
| workshop_admin_app | lib/src/features/* | auth, dashboard, home, jobs, reports, settings, staff, templates | admin_router.dart: 3 path entries, 1 redirect | api_client | routes: /signin, /workshop, /unauthorized; nested navigation lives inside WorkshopAdminHomePage |
| platform_admin_app | lib/src/features/* | audit, auth, checklist, dashboard, documents, governance, languages, localization, master_library, reference, settings, workshops | platform_router.dart: 39 path entries, 23 redirect entries | api_client | primary routes: /signin, /dashboard, /workshops, /checklist/items, /checklist/categories, /checklist/option-sets, /checklist/health, /configuration/transitions, /configuration/translations, /reports/document-types, /profile, /profile/languages, /audit-log |
| ui_gallery | none | none | none | none | lib/support only |

## Endpoints
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| controller | base path | method + path |
|---|---|---|
| AuthController | /api/v1/auth | POST /login, /refresh, /2fa/verify, /2fa/enroll, /2fa/confirm, /2fa/recovery-codes, /logout, /change-password, /logout-all; GET /me |
| StaffController | /api/v1/workshop | GET /staff; POST /technicians, /technicians/{userId}/password-reset |
| WorkshopController | /api/v1 | GET /workshops/{workshopId} |
| PlatformController | /api/v1/platform | GET /workshops, /workshops/{workshopId} |
| PlatformHierarchyController | /api/v1/platform | GET /hierarchy, /workshops/{workshopId}/hierarchy, /audit-events, /audit-events/export; POST /users, /users/{userId}/{password-reset,disable,reactivate,transfer} |
| PlatformWorkshopController | /api/v1/platform/workshops | POST; PUT /{id}; POST /{id}/{deactivate,reactivate} |
| WorkshopJobAdminController | /api/v1/workshop | GET /template-versions/available, /template-versions/{versionId}, /jobs, /jobs/counts, /dashboard, /jobs/{id}, /jobs/{id}/assignments, /jobs/{id}/review, /jobs/{id}/publish-checklist, /jobs/{id}/public-link, /jobs/{id}/qr, /jobs/{id}/documents, /jobs/{id}/documents/{documentId}/content, /notifications; POST /jobs, /jobs/{id}/{assign,cancel,approve,reject,publish,unpublish,rotate-token,revoke}, /jobs/{id}/documents/{type}/retry, /notifications/{id}/read; PUT /jobs/{id}, /jobs/{id}/consent |
| WorkshopJobController | /api/v1/workshop/legacy/jobs | GET /counts, GET, POST; POST /{id}/{assign,cancel}; GET /{id}/assignments |
| TechnicianInspectionController | /api/v1/technician | GET /jobs, /jobs/{id}, /jobs/{id}/checklist, /jobs/{id}/summary, /jobs/{id}/review, /jobs/{id}/items/{itemCode}/evidence, /jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content; PUT /jobs/{id}/items/{itemCode}, /jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content; POST /jobs/{id}/{signature,complete,sync}, /jobs/{id}/items/{itemCode}/evidence/init, /jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete; DELETE /jobs/{id}/items/{itemCode}/evidence/{evidenceId} |
| VehiclePhotoController | /api/v1/technician/jobs/{jobId}/vehicle-photo | POST; PUT /{photoId}/content; POST /{photoId}/complete; GET; GET /content; DELETE |
| MasterContentController | /api/v1/platform/master | GET /categories, /items, /items/{id}, /items/{id}/versions, /reasons, /equipment, /dropdowns, /guide-images, /guide-images/{id}/content; POST /categories, /items, /items/{id}/versions, /reasons, /equipment, /dropdowns, /dropdowns/{id}/values, /guide-images, /guide-images/{id}/retire, /categories/{id}/retire, /items/{id}/versions/{versionId}/publish, /items/{id}/retire; PUT /categories/{id}, /items/{id}/versions/{versionId}/translations/{locale}, /items/{id}/versions/{versionId}/rules |
| PlatformMasterConfigController | /api/v1/platform/master | GET /items/{id}/metadata, /items/{id}/versions/{versionId}/{config,evidence-rules,issue-fields,measurement-bands}; PUT /categories/reorder, /items/reorder, /items/{id}/metadata, /items/{id}/versions/{versionId}/{evidence-rules,issue-fields,measurement-bands}; POST /items/{id}/draft |
| PlatformOptionSetController | /api/v1/platform/master/option-sets | GET, /{id}, /{id}/values; POST, /{id}/values, /{id}/retire, /{id}/values/{valueId}/retire; PUT /{id}, /{id}/values/{valueId}, /{id}/values/reorder |
| PlatformTemplateController | /api/v1/platform/master/templates | GET, /{id}, /{id}/versions/{versionId}; POST, /{id}/versions, /{id}/versions/{versionId}/{publish,approve,reject}, /{id}/retire; PUT /{id}, /{id}/versions/{versionId}/{categories,items} |
| WorkshopTemplateController | /api/v1/workshop/templates | GET, /versions, /{id}, /{id}/versions, /{id}/versions/{versionId}, /{id}/preview; POST, /{id}/draft, /{id}/publish, /{id}/retire; PUT /{id}/draft |
| WorkshopMasterController | /api/v1/workshop/master | GET /categories, /items, /items/{versionId} |
| PlatformDocumentTypeController | /api/v1/platform/document-types | GET; POST; PUT /{id}, /reorder; POST /{id}/retire |
| ReferenceController | /api/v1/reference | GET /statuses/{statusType}, /enums/{enumCode}, /transitions/{entity}, /dropdowns/{setCode}, /{domain}/{key}/impact; POST /statuses/{statusType}, /enums/{enumCode}, /statuses/{statusType}/{code}/{publish,retire}, /enums/{enumCode}/{code}/{publish,retire}; PUT /statuses/{statusType}/{code}, /statuses/{statusType}/reorder, /enums/{enumCode}/reorder, /enums/{enumCode}/{code}, /transitions/{entity} |
| PlatformGovernanceController | /api/v1/platform | GET /config-health, /config-health/{entityType}, /master/{entityType}/{id}/impact, /releases; POST /releases, /releases/{id}/{submit,approve,publish,deprecate} |
| PlatformSeedController | /api/v1/platform/seed | POST /default-checklist |
| PlatformDashboardController | /api/v1/platform/dashboard | GET |
| PlatformOverviewController | /api/v1/platform/overview | GET |
| PlatformLanguageController | /api/v1/platform/i18n | GET /languages, /languages/{code}/apps, /languages/catalog, /coverage, /languages/{code}/{backlog,readiness}; POST /languages, /languages/{code}/go-live; PUT /translations; DELETE /languages/{code} |
| PlatformContentTranslationController | /api/v1/platform/i18n/content | GET /languages, /review, /review/summary, /jobs/failed, /units, /coverage; POST /backfill, /jobs/retry, /{entityType}/{entityId}/{field}/review, /review/bulk-approve, /review/approve-selected; PUT /{entityType}/{entityId}/{field}; DELETE /{entityType}/{entityId}/{field} |
| TranslationGlossaryController | /api/v1/platform/i18n/glossary | GET; POST; PUT /{id}; DELETE /{id} |
| I18nController | /api/v1/i18n | GET /languages, /me; PUT /me |
| UiMessageController | /api/v1/i18n/ui-messages | GET /{client}/manifest, /{client}/bundle, /manifest, /bundle |
| WorkshopReportController | /api/v1/workshop/jobs/{jobId}/report | GET; GET /pdf; POST /retry, /link, /link/revoke; PUT /pdf-download |
| PublicReportController | /r/*, /report/* | GET /r/unavailable, /r/{token}, /r/{token}/photo/{derivativeId}, /r/{token}/video/{derivativeId}, /r/{token}/pdf, /r/{token}/vehicle-photo (each has /report/ alias) |
| WorkshopDeliveryController | /api/v1/workshop/jobs/{jobId}/deliveries | POST; GET; POST /{deliveryId}/retry |
| PlatformDeliveryController | /api/v1/platform/deliveries | GET |
| DeliveryChannelsController | /api/v1/workshop/delivery-channels | GET |
| DeliveryWebhookController | /api/v1/delivery/webhooks | POST /{provider} (header X-Delivery-Signature, @PermitAll) |
| ApiExceptionHandler | none | @RestControllerAdvice, no routes |
| Spring framework | /actuator, /v3/api-docs | GET /actuator/health, /actuator/info, /actuator/prometheus; GET /v3/api-docs, /swagger-ui.html (both disabled in prod profile) |

## Entities and tables
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| entity | table | migration | notes |
|---|---|---|---|
| Workshop | workshops | V1__core_tenancy_auth.sql | |
| User | users | V1__core_tenancy_auth.sql | |
| WorkshopMembership | workshop_memberships | V1__core_tenancy_auth.sql | |
| RefreshToken | refresh_tokens | V1__core_tenancy_auth.sql | |
| AuditEvent | audit_events | V2__audit_events.sql | |
| Invitation | invitations | V3__platform_hierarchy.sql | |
| MasterCategory | master_categories | V4__master_content.sql | |
| MasterInspectionItem | master_inspection_items | V4__master_content.sql | |
| MasterItemVersion | master_item_versions | V4__master_content.sql | |
| LocalizedContent | localized_content | V4__master_content.sql | |
| MasterReason | master_reasons | V4__master_content.sql | |
| Equipment | equipment | V4__master_content.sql | |
| MasterDropdown | master_dropdowns | V4__master_content.sql | |
| MasterDropdownValue | master_dropdown_values | V4__master_content.sql | |
| GuideImage | guide_images | V4__master_content.sql | |
| WorkshopTemplate | workshop_templates | V5__workshop_templates_and_jobs.sql | |
| TemplateVersion | template_versions | V5__workshop_templates_and_jobs.sql | |
| TemplateItem | template_items | V5__workshop_templates_and_jobs.sql | |
| InspectionJob | inspection_jobs | V5__workshop_templates_and_jobs.sql | |
| JobAssignment | job_assignments | V5__workshop_templates_and_jobs.sql | |
| InspectionItemSnapshot | inspection_item_snapshots | V7__inspection_execution.sql | |
| Assessment | assessments | V7__inspection_execution.sql | |
| Finding | findings | V7__inspection_execution.sql | |
| InspectionFinalSnapshot | inspection_final_snapshots | V7__inspection_execution.sql | |
| ConsentRecord | consent_records | V7__inspection_execution.sql | |
| InspectionStatusHistory | inspection_status_history | V7__inspection_execution.sql | |
| EvidenceAsset | evidence_assets | V7__inspection_execution.sql | |
| EvidenceDerivative | evidence_derivatives | V7__inspection_execution.sql | |
| Report | reports | V10__reports_public_links.sql | |
| ReportVersion | report_versions | V10__reports_public_links.sql | |
| ReportGenerationJob | report_generation_jobs | V10__reports_public_links.sql | |
| ReportArtifact | report_artifacts | V10__reports_public_links.sql | |
| PublicShareLink | public_share_links | V10__reports_public_links.sql | |
| DeliveryRequestEntity | delivery_requests | V12__delivery.sql | |
| DeliveryAttempt | delivery_attempts | V12__delivery.sql | |
| DeliveryWebhookEvent | delivery_webhook_events | V12__delivery.sql | provider + eventId dedupe |
| TotpRecoveryCode | totp_recovery_codes | V17__totp_recovery_and_lockout.sql | |
| AccountIdempotencyKey | account_idempotency_keys | V18__account_idempotency_keys.sql | |
| (no JPA entity) | platform_languages | V100__platform_admin_clean_baseline.sql | part of platform_* schema |
| (no JPA entity) | platform_outbox_events | V100__platform_admin_clean_baseline.sql | written by OutboxService |
| (no JPA entity) | platform_jobs | V105__workshop_jobs_clean.sql | |
| (no JPA entity) | platform_assessments | V106__technician_inspection.sql | |
| (no JPA entity) | platform_settings | V116__platform_settings.sql | dropped by V119 |
| (no JPA entity) | platform_ui_message_generation_jobs | V117__platform_ui_message_generation_jobs.sql | |
| (no JPA entity) | reference_domain | V125__reference_taxonomy.sql | |
| (no JPA entity) | status_transition | V125__reference_taxonomy.sql | |
| (no JPA entity) | content_translation | V129__content_translation.sql | |
| (no JPA entity) | content_translation_job | V130__content_translation_jobs.sql | |
| (no JPA entity) | translation_glossary | V131__translation_glossary.sql | |
| (no JPA entity) | platform_job_media | V139__platform_job_media.sql | |
| note | db/archive/v1/* | not in Flyway locations | 36 SQL in resources/db/migration, 8 SQL in resources/db/migration-mysql, 11 Java in java/db/migration; 55 migrations applied on a fresh DB (highest V141); archived v1 SQL not applied |

## Contracts
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| contract | path | version | consumers |
|---|---|---|---|
| REST API (Spring MVC controllers) | server/src/main/java/com/truereport/**/api/*.java | v1 (URL prefix /api/v1) | all 3 Flutter apps via client/packages/api_client |
| OpenAPI document (generated, not checked in) | /v3/api-docs · /swagger-ui.html from application.yml | springdoc 3.2.0 | dev only; disabled in application-prod.yml |
| Dart API surface | client/packages/api_client/lib/src/api_endpoints.dart, api_config.dart, problem_details.dart | ? | platform_admin_app, technician_app, workshop_admin_app, auth, reference_data |
| Flyway migration contract | server/src/main/resources/db/migration + db/migration-mysql | V1–V141 (SQL + Java) | truereport-server at startup; ddl-auto=validate |
| UI message catalogs | server/src/main/resources/i18n/{common,platform_admin,technician,workshop_admin} | ? | served by /api/v1/i18n/ui-messages/{client}/bundle |
| Delivery webhook | DeliveryWebhookController.java + DeliveryWebhookService.java | v1 | external delivery providers; header X-Delivery-Signature |

## Backend services
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| service | path | stack | port | health |
|---|---|---|---|---|
| truereport-server | server | Spring Boot 4.1.2, Java 25, Spring Modulith 2.1.2, Flyway 13.12 | 8080 (SERVER_PORT) | /actuator/health |
| MySQL database | deploy/docker-compose.yml service db | mysql:8.4 | 3306 (compose internal) | mysqladmin ping |
| LibreTranslate | deploy/docker-compose.yml service libretranslate | libretranslate/libretranslate:v1.10.0 | 5000 (compose internal) | scripts/healthcheck.py |
| SMTP (dev) | application.yml spring.mail | localhost SMTP | 1025 (SMTP_PORT) | ? |

## Cross-app flows
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| flow | actor app | observer app | carried by |
|---|---|---|---|
| Job lifecycle events | workshop_admin_app via /api/v1/workshop jobs endpoints | ? | OutboxService.publish → platform_outbox_events with types JOB_CREATED, JOB_UPDATED, JOB_ASSIGNED, JOB_CANCELLED, JOB_APPROVED, JOB_REJECTED, JOB_PUBLISHED, JOB_UNPUBLISHED, PUBLIC_LINK_ROTATED, PUBLIC_LINK_REVOKED |
| Inspection completion | technician_app via /api/v1/technician jobs endpoints | ? | OutboxService.publish → platform_outbox_events type JOB_COMPLETED |
| Report creation on finalization | server/jobs InspectionFinalizedEvent | server/reports ReportFinalizationListener | @EventListener → ReportService.createForFinalized; publisher not found in code |
| Delivery dispatch and callbacks | workshop_admin_app via /api/v1/workshop/jobs/{jobId}/deliveries | external email/webhook providers | @Scheduled DeliveryScheduler + DeliveryService → POST /api/v1/delivery/webhooks/{provider} → delivery_webhook_events dedupe |
| Content translation | platform_admin_app via /api/v1/platform/i18n/content | technician_app, workshop_admin_app, platform_admin_app | ContentTranslationWorker (@Scheduled) → content_translation* tables → LibreTranslate → /api/v1/i18n/ui-messages/{client}/bundle |
| Shared job/checklist state | technician_app, workshop_admin_app, platform_admin_app | same 3 apps | shared tables platform_jobs, platform_assessments, platform_job_media accessed over REST |

## Commands and scripts
<!-- checked: 2026-11-30 · 4f7ccfb+WT · limit 50 commits -->
| command | runs | source |
|---|---|---|
| npm run gate | all 4 repo gates | root package.json |
| npm run gate:literals / gate:taxonomy / gate:code-arrays | individual gates | root package.json → tools/gate_no_literals.js, gate_no_status_switch.js, gate_no_code_arrays.js |
| melos analyze / melos format | all workspace members | client/pubspec.yaml melos scripts |
| flutter pub get | Flutter workspace | .github/workflows/ci.yml |
| flutter analyze --fatal-infos | Flutter workspace | .github/workflows/ci.yml |
| flutter test | technician_app | .github/workflows/ci.yml |
| flutter run -d web-server --web-port 8145 --web-hostname 127.0.0.1 | technician_app e2e | client/apps/technician_app/run-e2e-app.ps1 |
| mvn -B -DskipTests package | server build | .github/workflows/ci.yml |
| mvn spring-boot:run | server dev (dev profile) | run-backend.ps1, server/start-mysql-backend.ps1 |
| docker compose up -d --build | db + libretranslate + api | deploy/README.md, deploy/docker-compose.yml |
| tools/ensure-libretranslate.ps1 / tools/run-libretranslate.ps1 | local LibreTranslate on 127.0.0.1:5000 | run-backend.ps1, tools/ |
| node tools/e2e_create_job.js | API smoke test against 127.0.0.1:8080 | tools/e2e_create_job.js |
| node tools/audit_hardcoded_strings.js | string audit | tools/ |
| gitleaks | secret scan | .github/workflows/ci.yml |
