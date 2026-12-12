# INVENTORY — AUDIT.1 Q0

## API surface (from /v3/api-docs)

- Paths: 216 · Operations: 252 · Schemas: 243
- Java mapping annotations found: 236

### Operations by tag

- workshop-job-admin-controller: 37
- master-content-controller: 24
- technician-inspection-controller: 20
- reference-controller: 16
- platform-content-translation-controller: 13
- platform-master-config-controller: 12
- platform-template-controller: 12
- workshop-template-controller: 12
- auth-controller: 10
- platform-language-controller: 10
- platform-option-set-controller: 10
- platform-hierarchy-controller: 9
- platform-governance-controller: 9
- vehicle-photo-controller: 6
- workshop-report-controller: 6
- platform-document-type-controller: 5
- staff-controller: 5
- ui-message-controller: 4
- translation-glossary-controller: 4
- platform-workshop-controller: 4
- i-18n-controller: 3
- technician-notification-controller: 3
- workshop-delivery-controller: 3
- workshop-job-controller: 3
- workshop-master-controller: 3
- platform-controller: 2
- delivery-webhook-controller: 1
- platform-dashboard-controller: 1
- platform-delivery-controller: 1
- platform-overview-controller: 1
- platform-seed-controller: 1
- delivery-channels-controller: 1
- workshop-controller: 1

### Reconciliation (java annotations vs api-docs)

- In source annotations but NOT in api-docs (normalized): 6

- `GET /r/unavailable`
- `GET /r/{}`
- `GET /r/{}/pdf`
- `GET /r/{}/photo/{}`
- `GET /r/{}/vehicle-photo`
- `GET /r/{}/video/{}`

- In api-docs but NOT found as annotations (normalized): 23

- `DELETE /api/v1/technician/jobs/{}/vehicle-photo`
- `GET /api/v1/platform/dashboard`
- `GET /api/v1/platform/deliveries`
- `GET /api/v1/platform/document-types`
- `GET /api/v1/platform/i18n/glossary`
- `GET /api/v1/platform/master/option-sets`
- `GET /api/v1/platform/master/templates`
- `GET /api/v1/platform/overview`
- `GET /api/v1/technician/jobs/{}/vehicle-photo`
- `GET /api/v1/technician/notifications`
- `GET /api/v1/workshop/delivery-channels`
- `GET /api/v1/workshop/jobs/{}/deliveries`
- `GET /api/v1/workshop/jobs/{}/report`
- `GET /api/v1/workshop/legacy/jobs`
- `GET /api/v1/workshop/templates`
- `POST /api/v1/platform/document-types`
- `POST /api/v1/platform/i18n/glossary`
- `POST /api/v1/platform/master/option-sets`
- `POST /api/v1/platform/master/templates`
- `POST /api/v1/platform/workshops`
- `POST /api/v1/technician/jobs/{}/vehicle-photo`
- `POST /api/v1/workshop/jobs/{}/deliveries`
- `POST /api/v1/workshop/templates`

## Client routes (from app routers)

| App | Route path | Router file |
|---|---|---|
| platform | `/` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/signin` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/dashboard` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/workshops` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `new` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `add-staff` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `register` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `details` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `:id/edit` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `:id` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist/items` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `new` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `:id/edit` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist/categories` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist/option-sets` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist/templates` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `:id` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/checklist/health` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration/statuses` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration/enums` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration/dropdowns` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration/transitions` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/configuration/translations` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/reports` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/reports/document-types` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/profile` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/profile/languages` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/settings` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/settings/languages` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/audit-log` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/master-library` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/master-library/categories` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/master-library/option-sets` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/master-library/new` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/master-library/:id/edit` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/config-health` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/document-types` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/languages` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/data-catalogues` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| platform | `/equipment` | client/apps/platform_admin_app/lib/src/platform_router.dart |
| workshop | `ROUTER NOT FOUND client/apps/workshop_admin_app/lib/src/workshop_router.dart candidates=E:\syed_moiz_ali\bitlogix\truereport\client/apps\platform_admin_app\lib\src\platform_router.dart,E:\syed_moiz_ali\bitlogix\truereport\client/apps\technician_app\lib\src\technician_router.dart,E:\syed_moiz_ali\bitlogix\truereport\client/apps\workshop_admin_app\lib\src\admin_router.dart` |  |
| technician | `/signin` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/profile` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/sync` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/inbox` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/sync/conflicts/:id` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs/:id` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs/:id/items/:itemCode` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs/:id/summary` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs/:id/signature` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/jobs/:id/completed` | client/apps/technician_app/lib/src/technician_router.dart |
| technician | `/unauthorized` | client/apps/technician_app/lib/src/technician_router.dart |

## Database migrations

- Files: 52 · CREATE TABLE names parsed: 94 · FOREIGN KEY mentions: 92 · UNIQUE mentions: 71 · CREATE INDEX: 103

| Table | First migration |
|---|---|
| `account_idempotency_keys` | V18__account_idempotency_keys.sql |
| `assessments` | V7__inspection_execution.sql |
| `audit_events` | V2__audit_events.sql |
| `consent_records` | V7__inspection_execution.sql |
| `content_translation` | V129__content_translation.sql |
| `content_translation_job` | V130__content_translation_jobs.sql |
| `delivery_attempts` | V12__delivery.sql |
| `delivery_requests` | V12__delivery.sql |
| `delivery_webhook_events` | V12__delivery.sql |
| `equipment` | V4__master_content.sql |
| `evidence_assets` | V7__inspection_execution.sql |
| `evidence_derivatives` | V7__inspection_execution.sql |
| `findings` | V7__inspection_execution.sql |
| `guide_images` | V4__master_content.sql |
| `inspection_final_snapshots` | V7__inspection_execution.sql |
| `inspection_item_snapshots` | V7__inspection_execution.sql |
| `inspection_jobs` | V5__workshop_templates_and_jobs.sql |
| `inspection_status_history` | V7__inspection_execution.sql |
| `invitations` | V3__platform_hierarchy.sql |
| `job_assignments` | V5__workshop_templates_and_jobs.sql |
| `localized_content` | V4__master_content.sql |
| `master_categories` | V4__master_content.sql |
| `master_dropdown_values` | V4__master_content.sql |
| `master_dropdowns` | V4__master_content.sql |
| `master_inspection_items` | V4__master_content.sql |
| `master_item_versions` | V4__master_content.sql |
| `master_reasons` | V4__master_content.sql |
| `platform_assessment_issue_values` | V106__technician_inspection.sql |
| `platform_assessment_measurements` | V106__technician_inspection.sql |
| `platform_assessments` | V106__technician_inspection.sql |
| `platform_audit_events` | V100__platform_admin_clean_baseline.sql |
| `platform_categories` | V101__platform_clean_content.sql |
| `platform_category_config` | V100__platform_admin_clean_baseline.sql |
| `platform_change_requests` | V100__platform_admin_clean_baseline.sql |
| `platform_document_types` | V100__platform_admin_clean_baseline.sql |
| `platform_evidence_assets` | V106__technician_inspection.sql |
| `platform_evidence_derivatives` | V106__technician_inspection.sql |
| `platform_evidence_rules` | V100__platform_admin_clean_baseline.sql |
| `platform_grade_boundaries` | V100__platform_admin_clean_baseline.sql |
| `platform_guide_images` | V101__platform_clean_content.sql |
| `platform_idempotency_keys` | V100__platform_admin_clean_baseline.sql |
| `platform_issue_field_options` | V100__platform_admin_clean_baseline.sql |
| `platform_issue_fields` | V100__platform_admin_clean_baseline.sql |
| `platform_item_metadata` | V100__platform_admin_clean_baseline.sql |
| `platform_item_versions` | V101__platform_clean_content.sql |
| `platform_items` | V101__platform_clean_content.sql |
| `platform_job_approvals` | V105__workshop_jobs_clean.sql |
| `platform_job_assignments` | V105__workshop_jobs_clean.sql |
| `platform_job_checklists` | V106__technician_inspection.sql |
| `platform_job_media` | V139__platform_job_media.sql |
| `platform_job_results` | V105__workshop_jobs_clean.sql |
| `platform_job_review_comments` | V154__item_review_change_requests.sql |
| `platform_job_signatures` | V106__technician_inspection.sql |
| `platform_job_status_history` | V105__workshop_jobs_clean.sql |
| `platform_job_submissions` | V148__inspection_submission_revisions.sql |
| `platform_jobs` | V105__workshop_jobs_clean.sql |
| `platform_languages` | V100__platform_admin_clean_baseline.sql |
| `platform_measurement_bands` | V100__platform_admin_clean_baseline.sql |
| `platform_notifications` | V105__workshop_jobs_clean.sql |
| `platform_option_sets` | V100__platform_admin_clean_baseline.sql |
| `platform_option_values` | V100__platform_admin_clean_baseline.sql |
| `platform_outbox_events` | V100__platform_admin_clean_baseline.sql |
| `platform_public_links` | V105__workshop_jobs_clean.sql |
| `platform_releases` | V100__platform_admin_clean_baseline.sql |
| `platform_report_documents` | V105__workshop_jobs_clean.sql |
| `platform_report_versions` | V105__workshop_jobs_clean.sql |
| `platform_score_bands` | V100__platform_admin_clean_baseline.sql |
| `platform_scoring_rules` | V100__platform_admin_clean_baseline.sql |
| `platform_settings` | V116__platform_settings.sql |
| `platform_sync_conflicts` | V106__technician_inspection.sql |
| `platform_template_categories` | V107__template_categories.sql |
| `platform_template_items` | V100__platform_admin_clean_baseline.sql |
| `platform_template_versions` | V100__platform_admin_clean_baseline.sql |
| `platform_templates` | V100__platform_admin_clean_baseline.sql |
| `platform_translations` | V108__platform_language_lifecycle.sql |
| `platform_ui_message_generation_jobs` | V117__platform_ui_message_generation_jobs.sql |
| `platform_user_language_preferences` | V100__platform_admin_clean_baseline.sql |
| `public_share_links` | V10__reports_public_links.sql |
| `reference_domain` | V125__reference_taxonomy.sql |
| `refresh_tokens` | V1__core_tenancy_auth.sql |
| `report_artifacts` | V10__reports_public_links.sql |
| `report_generation_jobs` | V10__reports_public_links.sql |
| `report_versions` | V10__reports_public_links.sql |
| `reports` | V10__reports_public_links.sql |
| `status_transition` | V125__reference_taxonomy.sql |
| `template_items` | V5__workshop_templates_and_jobs.sql |
| `template_versions` | V5__workshop_templates_and_jobs.sql |
| `totp_recovery_codes` | V17__totp_recovery_and_lockout.sql |
| `translatable_field` | V129__content_translation.sql |
| `translation_glossary` | V131__translation_glossary.sql |
| `users` | V1__core_tenancy_auth.sql |
| `workshop_memberships` | V1__core_tenancy_auth.sql |
| `workshop_templates` | V5__workshop_templates_and_jobs.sql |
| `workshops` | V1__core_tenancy_auth.sql |
