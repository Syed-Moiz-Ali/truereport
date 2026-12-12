# API-MATRIX — generated from /v3/api-docs (evidence/Q0/openapi.json)

Paths: 216 · Operations: 252 · Schemas: 243

## Operations by tag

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

## All operations

| # | Method | Path | OperationId | Tags | Security | Params | RequestBody | Response codes |
|---|---|---|---|---|---|---|---|---|
| 1 | POST | `/api/v1/auth/2fa/confirm` | confirm | auth-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/TwoFactorConfirmRequest'} | 200 |
| 2 | POST | `/api/v1/auth/2fa/enroll` | enroll | auth-controller | none(permitAll-ish) | - |  | 200 |
| 3 | POST | `/api/v1/auth/2fa/recovery-codes` | recoveryCodes | auth-controller | none(permitAll-ish) | - |  | 200 |
| 4 | POST | `/api/v1/auth/2fa/verify` | verifyTwoFactor | auth-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/TwoFactorVerifyRequest'} | 200 |
| 5 | POST | `/api/v1/auth/change-password` | changePassword | auth-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ChangePasswordRequest'} | 200 |
| 6 | POST | `/api/v1/auth/login` | login | auth-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/LoginRequest'} | 200 |
| 7 | POST | `/api/v1/auth/logout` | logout | auth-controller | none(permitAll-ish) | - |  | 200 |
| 8 | POST | `/api/v1/auth/logout-all` | logoutAll | auth-controller | none(permitAll-ish) | - |  | 200 |
| 9 | GET | `/api/v1/auth/me` | me_1 | auth-controller | none(permitAll-ish) | - |  | 200 |
| 10 | POST | `/api/v1/auth/refresh` | refresh | auth-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/RefreshRequest'} | 200 |
| 11 | POST | `/api/v1/delivery/webhooks/{provider}` | webhook | delivery-webhook-controller | none(permitAll-ish) | provider(path*); X-Delivery-Signature(header*) | application/json:{'type': 'string'} | 200 |
| 12 | GET | `/api/v1/i18n/languages` | languages_2 | i-18n-controller | none(permitAll-ish) | - |  | 200 |
| 13 | GET | `/api/v1/i18n/me` | me | i-18n-controller | none(permitAll-ish) | - |  | 200 |
| 14 | PUT | `/api/v1/i18n/me` | setMe | i-18n-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/SetLanguageRequest'} | 200 |
| 15 | GET | `/api/v1/i18n/ui-messages/bundle` | bundle | ui-message-controller | none(permitAll-ish) | lang(query); namespaces(query) |  | 200 |
| 16 | GET | `/api/v1/i18n/ui-messages/manifest` | manifest | ui-message-controller | none(permitAll-ish) | namespaces(query) |  | 200 |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | clientBundle | ui-message-controller | none(permitAll-ish) | client(path*); lang(query); namespaces(query) |  | 200 |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | clientManifest | ui-message-controller | none(permitAll-ish) | client(path*); namespaces(query) |  | 200 |
| 19 | GET | `/api/v1/platform/audit-events` | auditEvents | platform-hierarchy-controller | none(permitAll-ish) | action(query); entityType(query); actor(query); dateFrom(query); dateTo(query); search(query); sort(query); page(query); size(query); limit(query) |  | 200 |
| 20 | GET | `/api/v1/platform/audit-events/export` | exportAuditEvents | platform-hierarchy-controller | none(permitAll-ish) | format(query); action(query); entityType(query); actor(query); dateFrom(query); dateTo(query); search(query); sort(query) |  | 200 |
| 21 | GET | `/api/v1/platform/config-health` | configHealth | platform-governance-controller | none(permitAll-ish) | - |  | 200 |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | configHealth_1 | platform-governance-controller | none(permitAll-ish) | entityType(path*) |  | 200 |
| 23 | GET | `/api/v1/platform/dashboard` | dashboard_1 | platform-dashboard-controller | none(permitAll-ish) | days(query) |  | 200 |
| 24 | GET | `/api/v1/platform/deliveries` | list_9 | platform-delivery-controller | none(permitAll-ish) | - |  | 200 |
| 25 | GET | `/api/v1/platform/document-types` | list_6 | platform-document-type-controller | none(permitAll-ish) | - |  | 200 |
| 26 | POST | `/api/v1/platform/document-types` | create_6 | platform-document-type-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CreateDocumentTypeRequest'} | 200 |
| 27 | PUT | `/api/v1/platform/document-types/reorder` | reorder | platform-document-type-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ReorderDocumentTypesRequest'} | 200 |
| 28 | PUT | `/api/v1/platform/document-types/{id}` | update_5 | platform-document-type-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/UpdateDocumentTypeRequest'} | 200 |
| 29 | POST | `/api/v1/platform/document-types/{id}/retire` | retire_4 | platform-document-type-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 30 | GET | `/api/v1/platform/hierarchy` | hierarchy | platform-hierarchy-controller | none(permitAll-ish) | search(query); status(query) |  | 200 |
| 31 | POST | `/api/v1/platform/i18n/content/backfill` | backfill | platform-content-translation-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/BackfillRequest'} | 200 |
| 32 | GET | `/api/v1/platform/i18n/content/coverage` | coverage_1 | platform-content-translation-controller | none(permitAll-ish) | lang(query*); entityType(query) |  | 200 |
| 33 | GET | `/api/v1/platform/i18n/content/jobs/failed` | failedJobs | platform-content-translation-controller | none(permitAll-ish) | lang(query*); entityType(query); limit(query) |  | 200 |
| 34 | POST | `/api/v1/platform/i18n/content/jobs/retry` | retryFailed | platform-content-translation-controller | none(permitAll-ish) | - | application/json:{'type': 'object', 'additionalProperties': {}} | 200 |
| 35 | GET | `/api/v1/platform/i18n/content/languages` | languages_1 | platform-content-translation-controller | none(permitAll-ish) | - |  | 200 |
| 36 | GET | `/api/v1/platform/i18n/content/review` | reviewQueue | platform-content-translation-controller | none(permitAll-ish) | lang(query*); state(query); entityType(query); page(query); size(query) |  | 200 |
| 37 | POST | `/api/v1/platform/i18n/content/review/approve-selected` | approveSelected | platform-content-translation-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ApproveSelectedRequest'} | 200 |
| 38 | POST | `/api/v1/platform/i18n/content/review/bulk-approve` | bulkApprove | platform-content-translation-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/BulkApproveRequest'} | 200 |
| 39 | GET | `/api/v1/platform/i18n/content/review/summary` | reviewSummary | platform-content-translation-controller | none(permitAll-ish) | lang(query*); entityType(query) |  | 200 |
| 40 | GET | `/api/v1/platform/i18n/content/units` | units | platform-content-translation-controller | none(permitAll-ish) | lang(query); entityType(query); filter(query); query(query); page(query); size(query) |  | 200 |
| 41 | PUT | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | write | platform-content-translation-controller | none(permitAll-ish) | entityType(path*); entityId(path*); field(path*); lang(query*) | application/json:{'$ref': '#/components/schemas/TranslationBodyRequest'} | 200 |
| 42 | DELETE | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | delete_1 | platform-content-translation-controller | none(permitAll-ish) | entityType(path*); entityId(path*); field(path*); lang(query*) |  | 200 |
| 43 | POST | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}/review` | review | platform-content-translation-controller | none(permitAll-ish) | entityType(path*); entityId(path*); field(path*); lang(query*) | application/json:{'$ref': '#/components/schemas/ReviewRequest'} | 200 |
| 44 | GET | `/api/v1/platform/i18n/coverage` | coverage | platform-language-controller | none(permitAll-ish) | language(query*) |  | 200 |
| 45 | GET | `/api/v1/platform/i18n/glossary` | list_5 | translation-glossary-controller | none(permitAll-ish) | sourceLang(query); targetLang(query) |  | 200 |
| 46 | POST | `/api/v1/platform/i18n/glossary` | create_5 | translation-glossary-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/GlossaryRequest'} | 200 |
| 47 | PUT | `/api/v1/platform/i18n/glossary/{id}` | update_4 | translation-glossary-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/GlossaryRequest'} | 200 |
| 48 | DELETE | `/api/v1/platform/i18n/glossary/{id}` | delete | translation-glossary-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 49 | GET | `/api/v1/platform/i18n/languages` | languages | platform-language-controller | none(permitAll-ish) | - |  | 200 |
| 50 | POST | `/api/v1/platform/i18n/languages` | createLanguage | platform-language-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CreateLanguageRequest'} | 200 |
| 51 | GET | `/api/v1/platform/i18n/languages/catalog` | languageCatalog | platform-language-controller | none(permitAll-ish) | - |  | 200 |
| 52 | DELETE | `/api/v1/platform/i18n/languages/{code}` | retireLanguage | platform-language-controller | none(permitAll-ish) | code(path*) |  | 200 |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | appCoverage | platform-language-controller | none(permitAll-ish) | code(path*) |  | 200 |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | backlog | platform-language-controller | none(permitAll-ish) | code(path*) |  | 200 |
| 55 | POST | `/api/v1/platform/i18n/languages/{code}/go-live` | goLive | platform-language-controller | none(permitAll-ish) | code(path*) |  | 200 |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | readiness | platform-language-controller | none(permitAll-ish) | code(path*) |  | 200 |
| 57 | PUT | `/api/v1/platform/i18n/translations` | upsertTranslation | platform-language-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/UpsertTranslationRequest'} | 200 |
| 58 | GET | `/api/v1/platform/master/categories` | categories | master-content-controller | none(permitAll-ish) | lang(query) |  | 200 |
| 59 | POST | `/api/v1/platform/master/categories` | createCategory | master-content-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CategoryRequest'} | 200 |
| 60 | PUT | `/api/v1/platform/master/categories/reorder` | reorderCategories | platform-master-config-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ReorderIdsRequest'} | 200 |
| 61 | PUT | `/api/v1/platform/master/categories/{id}` | updateCategory | master-content-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/CategoryRequest'} | 200 |
| 62 | POST | `/api/v1/platform/master/categories/{id}/retire` | retireCategory | master-content-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 63 | GET | `/api/v1/platform/master/dropdowns` | dropdowns | master-content-controller | none(permitAll-ish) | - |  | 200 |
| 64 | POST | `/api/v1/platform/master/dropdowns` | createDropdown | master-content-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CatalogItemRequest'} | 200 |
| 65 | POST | `/api/v1/platform/master/dropdowns/{id}/values` | addDropdownValue | master-content-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/CatalogItemRequest'} | 200 |
| 66 | GET | `/api/v1/platform/master/equipment` | equipment | master-content-controller | none(permitAll-ish) | - |  | 200 |
| 67 | POST | `/api/v1/platform/master/equipment` | createEquipment | master-content-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CatalogItemRequest'} | 200 |
| 68 | GET | `/api/v1/platform/master/guide-images` | guideImages | master-content-controller | none(permitAll-ish) | - |  | 200 |
| 69 | POST | `/api/v1/platform/master/guide-images` | uploadGuideImage | master-content-controller | none(permitAll-ish) | altEn(query); licenceNote(query) | application/json:{'type': 'object', 'properties': {'file': {'type': 'string', 'format': 'binary'}}, 'required': ['file']} | 200 |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | guideImageContent | master-content-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 71 | POST | `/api/v1/platform/master/guide-images/{id}/retire` | retireGuideImage | master-content-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 72 | GET | `/api/v1/platform/master/items` | items | master-content-controller | none(permitAll-ish) | search(query); categoryId(query); status(query); lang(query) |  | 200 |
| 73 | POST | `/api/v1/platform/master/items` | createItem | master-content-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ItemCreateRequest'} | 200 |
| 74 | PUT | `/api/v1/platform/master/items/reorder` | reorderItems | platform-master-config-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/ReorderIdsRequest'} | 200 |
| 75 | GET | `/api/v1/platform/master/items/{id}` | item_1 | master-content-controller | none(permitAll-ish) | id(path*); lang(query) |  | 200 |
| 76 | POST | `/api/v1/platform/master/items/{id}/draft` | createDraft_3 | platform-master-config-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | metadata | platform-master-config-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 78 | PUT | `/api/v1/platform/master/items/{id}/metadata` | updateMetadata | platform-master-config-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/ItemMetadataRequest'} | 200 |
| 79 | POST | `/api/v1/platform/master/items/{id}/retire` | retire_3 | master-content-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | versions | master-content-controller | none(permitAll-ish) | id(path*); lang(query) |  | 200 |
| 81 | POST | `/api/v1/platform/master/items/{id}/versions` | createDraft_2 | master-content-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | config | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | evidenceRules | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 84 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | replaceEvidenceRules | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/EvidenceRulesRequest'} | 200 |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | issueFields | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 86 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | replaceIssueFields | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/IssueFieldsRequest'} | 200 |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | measurementBands | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 88 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | replaceMeasurementBands | platform-master-config-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/MeasurementBandsRequest'} | 200 |
| 89 | POST | `/api/v1/platform/master/items/{id}/versions/{versionId}/publish` | publish_4 | master-content-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 90 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/rules` | updateRules | master-content-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/RulesRequest'} | 200 |
| 91 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/translations/{locale}` | updateTranslation | master-content-controller | none(permitAll-ish) | id(path*); versionId(path*); locale(path*) | application/json:{'$ref': '#/components/schemas/TranslationRequest'} | 200 |
| 92 | GET | `/api/v1/platform/master/option-sets` | list_4 | platform-option-set-controller | none(permitAll-ish) | - |  | 200 |
| 93 | POST | `/api/v1/platform/master/option-sets` | create_4 | platform-option-set-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/OptionSetRequest'} | 200 |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | get | platform-option-set-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 95 | PUT | `/api/v1/platform/master/option-sets/{id}` | update_3 | platform-option-set-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/OptionSetRequest'} | 200 |
| 96 | POST | `/api/v1/platform/master/option-sets/{id}/retire` | retire_2 | platform-option-set-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | values | platform-option-set-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 98 | POST | `/api/v1/platform/master/option-sets/{id}/values` | addValue | platform-option-set-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/OptionValueRequest'} | 200 |
| 99 | PUT | `/api/v1/platform/master/option-sets/{id}/values/reorder` | reorderValues | platform-option-set-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/ReorderCodesRequest'} | 200 |
| 100 | PUT | `/api/v1/platform/master/option-sets/{id}/values/{valueId}` | updateValue | platform-option-set-controller | none(permitAll-ish) | id(path*); valueId(path*) | application/json:{'$ref': '#/components/schemas/OptionValueUpdateRequest'} | 200 |
| 101 | POST | `/api/v1/platform/master/option-sets/{id}/values/{valueId}/retire` | retireValue | platform-option-set-controller | none(permitAll-ish) | id(path*); valueId(path*) | application/json:{'$ref': '#/components/schemas/RetireOptionValueRequest'} | 200 |
| 102 | GET | `/api/v1/platform/master/reasons` | reasons | master-content-controller | none(permitAll-ish) | - |  | 200 |
| 103 | POST | `/api/v1/platform/master/reasons` | createReason | master-content-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CatalogItemRequest'} | 200 |
| 104 | GET | `/api/v1/platform/master/templates` | list_3 | platform-template-controller | none(permitAll-ish) | publishedOnly(query) |  | 200 |
| 105 | POST | `/api/v1/platform/master/templates` | create_3 | platform-template-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CreateTemplateRequest'} | 200 |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | detail | platform-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 107 | PUT | `/api/v1/platform/master/templates/{id}` | update_2 | platform-template-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/UpdateTemplateRequest'} | 200 |
| 108 | POST | `/api/v1/platform/master/templates/{id}/retire` | retire_1 | platform-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 109 | POST | `/api/v1/platform/master/templates/{id}/versions` | createDraft_1 | platform-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | version_1 | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 111 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/approve` | approve_2 | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 112 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/categories` | replaceCategories | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/TemplateCategoriesRequest'} | 200 |
| 113 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/items` | replaceItems | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/TemplateItemsRequest'} | 200 |
| 114 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/publish` | publish_3 | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 115 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/reject` | reject_1 | platform-template-controller | none(permitAll-ish) | id(path*); versionId(path*) | application/json:{'$ref': '#/components/schemas/RejectRequest'} | 200 |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | impact_1 | platform-governance-controller | none(permitAll-ish) | entityType(path*); id(path*) |  | 200 |
| 117 | GET | `/api/v1/platform/overview` | overview | platform-overview-controller | none(permitAll-ish) | - |  | 200 |
| 118 | GET | `/api/v1/platform/releases` | releases | platform-governance-controller | none(permitAll-ish) | - |  | 200 |
| 119 | POST | `/api/v1/platform/releases` | createRelease | platform-governance-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/CreateReleaseRequest'} | 200 |
| 120 | POST | `/api/v1/platform/releases/{id}/approve` | approve_1 | platform-governance-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/TransitionReleaseRequest'} | 200 |
| 121 | POST | `/api/v1/platform/releases/{id}/deprecate` | deprecate | platform-governance-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/TransitionReleaseRequest'} | 200 |
| 122 | POST | `/api/v1/platform/releases/{id}/publish` | publish_2 | platform-governance-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 123 | POST | `/api/v1/platform/releases/{id}/submit` | submit | platform-governance-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 124 | POST | `/api/v1/platform/seed/default-checklist` | seedDefaultChecklist | platform-seed-controller | none(permitAll-ish) | - |  | 200 |
| 125 | POST | `/api/v1/platform/users` | createUser | platform-hierarchy-controller | none(permitAll-ish) | Idempotency-Key(header*) | application/json:{'$ref': '#/components/schemas/CreateUserRequest'} | 200 |
| 126 | POST | `/api/v1/platform/users/{userId}/disable` | disable_1 | platform-hierarchy-controller | none(permitAll-ish) | userId(path*) | application/json:{'$ref': '#/components/schemas/AccountActionRequest'} | 200 |
| 127 | POST | `/api/v1/platform/users/{userId}/password-reset` | resetPassword | platform-hierarchy-controller | none(permitAll-ish) | userId(path*); Idempotency-Key(header*) | application/json:{'$ref': '#/components/schemas/PasswordResetRequest'} | 200 |
| 128 | POST | `/api/v1/platform/users/{userId}/reactivate` | reactivate_2 | platform-hierarchy-controller | none(permitAll-ish) | userId(path*) | application/json:{'$ref': '#/components/schemas/AccountActionRequest'} | 200 |
| 129 | POST | `/api/v1/platform/users/{userId}/transfer` | transfer | platform-hierarchy-controller | none(permitAll-ish) | userId(path*) | application/json:{'$ref': '#/components/schemas/TransferRequest'} | 200 |
| 130 | GET | `/api/v1/platform/workshops` | workshops | platform-controller | none(permitAll-ish) | - |  | 200 |
| 131 | POST | `/api/v1/platform/workshops` | create_2 | platform-workshop-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/WorkshopCreateRequest'} | 200 |
| 132 | PUT | `/api/v1/platform/workshops/{id}` | update_1 | platform-workshop-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/WorkshopUpdateRequest'} | 200 |
| 133 | POST | `/api/v1/platform/workshops/{id}/deactivate` | deactivate | platform-workshop-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/WorkshopReasonRequest'} | 200 |
| 134 | POST | `/api/v1/platform/workshops/{id}/reactivate` | reactivate_1 | platform-workshop-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/WorkshopReasonRequest'} | 200 |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | workshop | platform-controller | none(permitAll-ish) | workshopId(path*) |  | 200 |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | workshopDetail | platform-hierarchy-controller | none(permitAll-ish) | workshopId(path*) |  | 200 |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | dropdowns_1 | reference-controller | none(permitAll-ish) | setCode(path*); If-None-Match(header) |  | 200 |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | enums | reference-controller | none(permitAll-ish) | enumCode(path*); includeDraft(query); If-None-Match(header) |  | 200 |
| 139 | POST | `/api/v1/reference/enums/{enumCode}` | createEnum | reference-controller | none(permitAll-ish) | enumCode(path*) | application/json:{'$ref': '#/components/schemas/ReferenceWriteRequest'} | 200 |
| 140 | PUT | `/api/v1/reference/enums/{enumCode}/reorder` | reorderEnums | reference-controller | none(permitAll-ish) | enumCode(path*) | application/json:{'type': 'array', 'items': {'$ref': '#/components/schemas/ReorderEntry'}} | 200 |
| 141 | PUT | `/api/v1/reference/enums/{enumCode}/{code}` | updateEnum | reference-controller | none(permitAll-ish) | enumCode(path*); code(path*) | application/json:{'$ref': '#/components/schemas/ReferenceWriteRequest'} | 200 |
| 142 | POST | `/api/v1/reference/enums/{enumCode}/{code}/publish` | publishEnum | reference-controller | none(permitAll-ish) | enumCode(path*); code(path*) |  | 200 |
| 143 | POST | `/api/v1/reference/enums/{enumCode}/{code}/retire` | retireEnum | reference-controller | none(permitAll-ish) | enumCode(path*); code(path*) |  | 200 |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | statuses | reference-controller | none(permitAll-ish) | statusType(path*); includeDraft(query); If-None-Match(header) |  | 200 |
| 145 | POST | `/api/v1/reference/statuses/{statusType}` | createStatus | reference-controller | none(permitAll-ish) | statusType(path*) | application/json:{'$ref': '#/components/schemas/ReferenceWriteRequest'} | 200 |
| 146 | PUT | `/api/v1/reference/statuses/{statusType}/reorder` | reorderStatuses | reference-controller | none(permitAll-ish) | statusType(path*) | application/json:{'type': 'array', 'items': {'$ref': '#/components/schemas/ReorderEntry'}} | 200 |
| 147 | PUT | `/api/v1/reference/statuses/{statusType}/{code}` | updateStatus | reference-controller | none(permitAll-ish) | statusType(path*); code(path*) | application/json:{'$ref': '#/components/schemas/ReferenceWriteRequest'} | 200 |
| 148 | POST | `/api/v1/reference/statuses/{statusType}/{code}/publish` | publishStatus | reference-controller | none(permitAll-ish) | statusType(path*); code(path*) |  | 200 |
| 149 | POST | `/api/v1/reference/statuses/{statusType}/{code}/retire` | retireStatus | reference-controller | none(permitAll-ish) | statusType(path*); code(path*) |  | 200 |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | transitions | reference-controller | none(permitAll-ish) | entity(path*); If-None-Match(header) |  | 200 |
| 151 | PUT | `/api/v1/reference/transitions/{entity}` | replaceTransitions | reference-controller | none(permitAll-ish) | entity(path*) | application/json:{'type': 'array', 'items': {'$ref': '#/components/schemas/TransitionEntry'}} | 200 |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | impact | reference-controller | none(permitAll-ish) | domain(path*); key(path*) |  | 200 |
| 153 | GET | `/api/v1/technician/jobs` | jobs | technician-inspection-controller | none(permitAll-ish) | page(query); size(query); status(query) |  | 200 |
| 154 | GET | `/api/v1/technician/jobs/{id}` | job_1 | technician-inspection-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 155 | POST | `/api/v1/technician/jobs/{id}/accept` | acceptAssignment | technician-inspection-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/AssignmentDecisionRequest'} | 200 |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | checklist_1 | technician-inspection-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 157 | POST | `/api/v1/technician/jobs/{id}/complete` | complete_1 | technician-inspection-controller | none(permitAll-ish) | id(path*); Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/CompleteRequest'} | 200 |
| 158 | POST | `/api/v1/technician/jobs/{id}/decline` | declineAssignment | technician-inspection-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/AssignmentDecisionRequest'} | 200 |
| 159 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}` | assess | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*); Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/AssessmentRequest'} | 200 |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | evidence | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*) |  | 200 |
| 161 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/init` | initEvidence | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*) | application/json:{'$ref': '#/components/schemas/EvidenceInitRequest'} | 200 |
| 162 | DELETE | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}` | deleteEvidence | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*); evidenceId(path*) |  | 200 |
| 163 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete` | completeEvidence | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*); evidenceId(path*) | application/json:{'$ref': '#/components/schemas/EvidenceCompleteRequest'} | 200 |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | evidenceContent | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*); evidenceId(path*) |  | 200 |
| 165 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | uploadEvidence | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*); evidenceId(path*) | application/octet-stream:{'type': 'string', 'format': 'byte'} | 200 |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | review_2 | technician-inspection-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 167 | POST | `/api/v1/technician/jobs/{id}/signature` | signature | technician-inspection-controller | none(permitAll-ish) | id(path*); Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/SignatureRequest'} | 200 |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | summary | technician-inspection-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 169 | POST | `/api/v1/technician/jobs/{id}/sync` | sync | technician-inspection-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/SyncRequest'} | 200 |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | syncConflicts | technician-inspection-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | syncConflict | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*) |  | 200 |
| 172 | POST | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` | resolveConflict | technician-inspection-controller | none(permitAll-ish) | id(path*); itemCode(path*) | application/json:{'$ref': '#/components/schemas/ResolveConflictRequest'} | 200 |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | get_1 | vehicle-photo-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 174 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | init | vehicle-photo-controller | none(permitAll-ish) | jobId(path*) | application/json:{'$ref': '#/components/schemas/VehiclePhotoInitRequest'} | 200 |
| 175 | DELETE | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | delete_2 | vehicle-photo-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | content | vehicle-photo-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 177 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/complete` | complete | vehicle-photo-controller | none(permitAll-ish) | jobId(path*); photoId(path*) |  | 200 |
| 178 | PUT | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/content` | upload | vehicle-photo-controller | none(permitAll-ish) | jobId(path*); photoId(path*) | application/octet-stream:{'type': 'string', 'format': 'byte'} | 200 |
| 179 | GET | `/api/v1/technician/notifications` | list_8 | technician-notification-controller | none(permitAll-ish) | unreadOnly(query) |  | 200 |
| 180 | GET | `/api/v1/technician/notifications/paged` | listPaged | technician-notification-controller | none(permitAll-ish) | unreadOnly(query); page(query); size(query) |  | 200 |
| 181 | POST | `/api/v1/technician/notifications/{id}/read` | read | technician-notification-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 182 | GET | `/api/v1/workshop/dashboard` | dashboard | workshop-job-admin-controller | none(permitAll-ish) | days(query) |  | 200 |
| 183 | GET | `/api/v1/workshop/delivery-channels` | channels | delivery-channels-controller | none(permitAll-ish) | - |  | 200 |
| 184 | GET | `/api/v1/workshop/jobs` | list_1 | workshop-job-admin-controller | none(permitAll-ish) | page(query); size(query); status(query); search(query); from(query); to(query) |  | 200 |
| 185 | POST | `/api/v1/workshop/jobs` | create_1 | workshop-job-admin-controller | none(permitAll-ish) | Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/CreateJobRequest'} | 200 |
| 186 | GET | `/api/v1/workshop/jobs/counts` | counts_1 | workshop-job-admin-controller | none(permitAll-ish) | - |  | 200 |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | job | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 188 | PUT | `/api/v1/workshop/jobs/{id}` | update | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/UpdateJobRequest'} | 200 |
| 189 | PATCH | `/api/v1/workshop/jobs/{id}` | patch | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/PatchJobRequest'} | 200 |
| 190 | POST | `/api/v1/workshop/jobs/{id}/acknowledge` | acknowledge | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/RejectJobRequest'} | 200 |
| 191 | POST | `/api/v1/workshop/jobs/{id}/approve` | approve | workshop-job-admin-controller | none(permitAll-ish) | id(path*); Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/ApproveJobRequest'} | 200 |
| 192 | POST | `/api/v1/workshop/jobs/{id}/assign` | assign | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/AssignTechnicianRequest'} | 200 |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | assignments_1 | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 194 | POST | `/api/v1/workshop/jobs/{id}/cancel` | cancel | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/CancelJobRequest'} | 200 |
| 195 | POST | `/api/v1/workshop/jobs/{id}/close` | close | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/RejectJobRequest'} | 200 |
| 196 | PUT | `/api/v1/workshop/jobs/{id}/consent` | consent | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/JobConsentRequest'} | 200 |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | documents | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | documentContent | workshop-job-admin-controller | none(permitAll-ish) | id(path*); documentId(path*) |  | 200 |
| 199 | POST | `/api/v1/workshop/jobs/{id}/documents/{type}/retry` | retryDocument | workshop-job-admin-controller | none(permitAll-ish) | id(path*); type(path*) |  | 200 |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | reviewEvidenceContent | workshop-job-admin-controller | none(permitAll-ish) | id(path*); evidenceId(path*) |  | 200 |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | history | workshop-job-admin-controller | none(permitAll-ish) | id(path*); page(query); size(query) |  | 200 |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | publicLink | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 203 | POST | `/api/v1/workshop/jobs/{id}/publish` | publish_1 | workshop-job-admin-controller | none(permitAll-ish) | id(path*); Idempotency-Key(header) | application/json:{'$ref': '#/components/schemas/PublishJobRequest'} | 200 |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | checklist | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | qr | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 206 | POST | `/api/v1/workshop/jobs/{id}/reject` | reject | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/RejectJobRequest'} | 200 |
| 207 | POST | `/api/v1/workshop/jobs/{id}/reopen` | reopen | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/RejectJobRequest'} | 200 |
| 208 | POST | `/api/v1/workshop/jobs/{id}/reschedule` | reschedule | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/RescheduleJobRequest'} | 200 |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | review_1 | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 210 | POST | `/api/v1/workshop/jobs/{id}/revoke` | revoke_1 | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/ReasonRequest'} | 200 |
| 211 | POST | `/api/v1/workshop/jobs/{id}/rotate-token` | rotateToken | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | reviewSignatureContent | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | submissions | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 214 | POST | `/api/v1/workshop/jobs/{id}/unassign` | unassign | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/UnassignJobRequest'} | 200 |
| 215 | POST | `/api/v1/workshop/jobs/{id}/unpublish` | unpublish | workshop-job-admin-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/ReasonRequest'} | 200 |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | list_2 | workshop-delivery-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 217 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries` | send | workshop-delivery-controller | none(permitAll-ish) | jobId(path*); Idempotency-Key(header*) | application/json:{'$ref': '#/components/schemas/SendDeliveryRequest'} | 200 |
| 218 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries/{deliveryId}/retry` | retry_1 | workshop-delivery-controller | none(permitAll-ish) | jobId(path*); deliveryId(path*); Idempotency-Key(header*) |  | 200 |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | get_2 | workshop-report-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 220 | POST | `/api/v1/workshop/jobs/{jobId}/report/link` | activate | workshop-report-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 221 | POST | `/api/v1/workshop/jobs/{jobId}/report/link/revoke` | revoke | workshop-report-controller | none(permitAll-ish) | jobId(path*) | application/json:{'$ref': '#/components/schemas/RevokeLinkRequest'} | 200 |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | pdf | workshop-report-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 223 | PUT | `/api/v1/workshop/jobs/{jobId}/report/pdf-download` | pdfDownload | workshop-report-controller | none(permitAll-ish) | jobId(path*) | application/json:{'$ref': '#/components/schemas/PdfDownloadRequest'} | 200 |
| 224 | POST | `/api/v1/workshop/jobs/{jobId}/report/retry` | retry | workshop-report-controller | none(permitAll-ish) | jobId(path*) |  | 200 |
| 225 | GET | `/api/v1/workshop/legacy/jobs` | list_7 | workshop-job-controller | none(permitAll-ish) | search(query); status(query) |  | 200 |
| 226 | GET | `/api/v1/workshop/legacy/jobs/counts` | counts | workshop-job-controller | none(permitAll-ish) | - |  | 200 |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | assignments | workshop-job-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 228 | GET | `/api/v1/workshop/master/categories` | categories_1 | workshop-master-controller | none(permitAll-ish) | - |  | 200 |
| 229 | GET | `/api/v1/workshop/master/items` | items_1 | workshop-master-controller | none(permitAll-ish) | search(query); categoryId(query) |  | 200 |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | item | workshop-master-controller | none(permitAll-ish) | versionId(path*) |  | 200 |
| 231 | GET | `/api/v1/workshop/notifications` | notifications | workshop-job-admin-controller | none(permitAll-ish) | unreadOnly(query) |  | 200 |
| 232 | POST | `/api/v1/workshop/notifications/{id}/read` | markRead | workshop-job-admin-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 233 | GET | `/api/v1/workshop/staff` | staff | staff-controller | none(permitAll-ish) | - |  | 200 |
| 234 | POST | `/api/v1/workshop/technicians` | createTechnician | staff-controller | none(permitAll-ish) | Idempotency-Key(header*) | application/json:{'$ref': '#/components/schemas/CreateTechnicianRequest'} | 200 |
| 235 | POST | `/api/v1/workshop/technicians/{userId}/disable` | disable | staff-controller | none(permitAll-ish) | userId(path*) | application/json:{'$ref': '#/components/schemas/StaffStatusRequest'} | 200 |
| 236 | POST | `/api/v1/workshop/technicians/{userId}/password-reset` | resetTechnicianPassword | staff-controller | none(permitAll-ish) | userId(path*); Idempotency-Key(header*) | application/json:{'$ref': '#/components/schemas/PasswordResetRequest'} | 200 |
| 237 | POST | `/api/v1/workshop/technicians/{userId}/reactivate` | reactivate | staff-controller | none(permitAll-ish) | userId(path*) | application/json:{'$ref': '#/components/schemas/StaffStatusRequest'} | 200 |
| 238 | GET | `/api/v1/workshop/template-versions/available` | availableTemplates | workshop-job-admin-controller | none(permitAll-ish) | - |  | 200 |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | templateVersion | workshop-job-admin-controller | none(permitAll-ish) | versionId(path*) |  | 200 |
| 240 | GET | `/api/v1/workshop/templates` | list | workshop-template-controller | none(permitAll-ish) | includePlatform(query) |  | 200 |
| 241 | POST | `/api/v1/workshop/templates` | create | workshop-template-controller | none(permitAll-ish) | - | application/json:{'$ref': '#/components/schemas/TemplateCreateRequest'} | 200 |
| 242 | GET | `/api/v1/workshop/templates/versions` | publishedVersions | workshop-template-controller | none(permitAll-ish) | - |  | 200 |
| 243 | GET | `/api/v1/workshop/templates/{id}` | detail_1 | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 244 | POST | `/api/v1/workshop/templates/{id}/clone` | cloneTemplate | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 245 | PUT | `/api/v1/workshop/templates/{id}/draft` | saveDraft | workshop-template-controller | none(permitAll-ish) | id(path*) | application/json:{'$ref': '#/components/schemas/TemplateDraftRequest'} | 200 |
| 246 | POST | `/api/v1/workshop/templates/{id}/draft` | createDraft | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | preview | workshop-template-controller | none(permitAll-ish) | id(path*); versionId(query) |  | 200 |
| 248 | POST | `/api/v1/workshop/templates/{id}/publish` | publish | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 249 | POST | `/api/v1/workshop/templates/{id}/retire` | retire | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | versions_1 | workshop-template-controller | none(permitAll-ish) | id(path*) |  | 200 |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | version | workshop-template-controller | none(permitAll-ish) | id(path*); versionId(path*) |  | 200 |
| 252 | GET | `/api/v1/workshops/{workshopId}` | getWorkshop | workshop-controller | none(permitAll-ish) | workshopId(path*) |  | 200 |
