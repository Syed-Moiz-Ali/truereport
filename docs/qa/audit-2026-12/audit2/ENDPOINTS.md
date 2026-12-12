# ENDPOINTS — all 252 documented operations × AUDIT.1 Q2 + AUDIT.2 Wave B

Happy run? = AUDIT.2 Wave B mutating happy path executed (DB-asserted) or AUDIT.1 happy GET. DB asserted? = SQL before/after or post-hoc row verification in Wave B. Undocumented /r/* ops listed at end.

| # | Method | Path | Auth (expected role) | Happy run? | DB asserted? | Result (summary) |
|---|---|---|---|---|---|---|
| 1 | POST | `/api/v1/auth/2fa/confirm` | authenticated | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=409 |
| 2 | POST | `/api/v1/auth/2fa/enroll` | authenticated | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=409 |
| 3 | POST | `/api/v1/auth/2fa/recovery-codes` | authenticated | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=409 |
| 4 | POST | `/api/v1/auth/2fa/verify` | authenticated | NO | NO | Q2: anon=400,wrong-role=400,malformed-empty=400 |
| 5 | POST | `/api/v1/auth/change-password` | authenticated | NO | NO | Q2: anon=401,wrong-role=400,malformed-empty=400 |
| 6 | POST | `/api/v1/auth/login` | authenticated | YES (Wave B) | YES | Q2: anon=400,wrong-role=400,malformed-empty=400 |
| 7 | POST | `/api/v1/auth/logout` | authenticated | NO | NO | Q2: anon=401 |
| 8 | POST | `/api/v1/auth/logout-all` | authenticated | NO | NO | Q2: anon=401 |
| 9 | GET | `/api/v1/auth/me` | authenticated | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=200,happy=200 |
| 10 | POST | `/api/v1/auth/refresh` | authenticated | NO | NO | Q2: anon=400,wrong-role=400,malformed-empty=400 |
| 11 | POST | `/api/v1/delivery/webhooks/{provider}` | authenticated/public | NO | NO | Q2: anon=400,wrong-role=400,malformed-empty=400 |
| 12 | GET | `/api/v1/i18n/languages` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=200,wrong-role=200,happy=200 |
| 13 | GET | `/api/v1/i18n/me` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=200,happy=200 |
| 14 | PUT | `/api/v1/i18n/me` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=422,malformed-empty=422 |
| 15 | GET | `/api/v1/i18n/ui-messages/bundle` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=200,wrong-role=200,happy=200 |
| 16 | GET | `/api/v1/i18n/ui-messages/manifest` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=200,wrong-role=200,happy=200 |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=200,wrong-role=200,unknown-id=404,happy=200 |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=200,wrong-role=200,unknown-id=404,happy=200 |
| 19 | GET | `/api/v1/platform/audit-events` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200,bad-pagination=400 |
| 20 | GET | `/api/v1/platform/audit-events/export` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 21 | GET | `/api/v1/platform/config-health` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=200,happy=200 |
| 23 | GET | `/api/v1/platform/dashboard` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 24 | GET | `/api/v1/platform/deliveries` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 25 | GET | `/api/v1/platform/document-types` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 26 | POST | `/api/v1/platform/document-types` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 27 | PUT | `/api/v1/platform/document-types/reorder` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 28 | PUT | `/api/v1/platform/document-types/{id}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 29 | POST | `/api/v1/platform/document-types/{id}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 30 | GET | `/api/v1/platform/hierarchy` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 31 | POST | `/api/v1/platform/i18n/content/backfill` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403 |
| 32 | GET | `/api/v1/platform/i18n/content/coverage` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=422 |
| 33 | GET | `/api/v1/platform/i18n/content/jobs/failed` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 34 | POST | `/api/v1/platform/i18n/content/jobs/retry` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 35 | GET | `/api/v1/platform/i18n/content/languages` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 36 | GET | `/api/v1/platform/i18n/content/review` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,happy=200,bad-pagination=400 |
| 37 | POST | `/api/v1/platform/i18n/content/review/approve-selected` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 38 | POST | `/api/v1/platform/i18n/content/review/bulk-approve` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 39 | GET | `/api/v1/platform/i18n/content/review/summary` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 40 | GET | `/api/v1/platform/i18n/content/units` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=422,bad-pagination=422 |
| 41 | PUT | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 42 | DELETE | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 43 | POST | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}/review` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 44 | GET | `/api/v1/platform/i18n/coverage` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=422 |
| 45 | GET | `/api/v1/platform/i18n/glossary` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 46 | POST | `/api/v1/platform/i18n/glossary` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 47 | PUT | `/api/v1/platform/i18n/glossary/{id}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 48 | DELETE | `/api/v1/platform/i18n/glossary/{id}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 49 | GET | `/api/v1/platform/i18n/languages` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 50 | POST | `/api/v1/platform/i18n/languages` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 51 | GET | `/api/v1/platform/i18n/languages/catalog` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 52 | DELETE | `/api/v1/platform/i18n/languages/{code}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=200,happy=200 |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=422,happy=200 |
| 55 | POST | `/api/v1/platform/i18n/languages/{code}/go-live` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=422,happy=200 |
| 57 | PUT | `/api/v1/platform/i18n/translations` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 58 | GET | `/api/v1/platform/master/categories` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 59 | POST | `/api/v1/platform/master/categories` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 60 | PUT | `/api/v1/platform/master/categories/reorder` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 61 | PUT | `/api/v1/platform/master/categories/{id}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 62 | POST | `/api/v1/platform/master/categories/{id}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 63 | GET | `/api/v1/platform/master/dropdowns` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 64 | POST | `/api/v1/platform/master/dropdowns` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 65 | POST | `/api/v1/platform/master/dropdowns/{id}/values` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 66 | GET | `/api/v1/platform/master/equipment` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 67 | POST | `/api/v1/platform/master/equipment` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 68 | GET | `/api/v1/platform/master/guide-images` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 69 | POST | `/api/v1/platform/master/guide-images` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=500 |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 71 | POST | `/api/v1/platform/master/guide-images/{id}/retire` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 72 | GET | `/api/v1/platform/master/items` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 73 | POST | `/api/v1/platform/master/items` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 74 | PUT | `/api/v1/platform/master/items/reorder` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 75 | GET | `/api/v1/platform/master/items/{id}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 76 | POST | `/api/v1/platform/master/items/{id}/draft` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 78 | PUT | `/api/v1/platform/master/items/{id}/metadata` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 79 | POST | `/api/v1/platform/master/items/{id}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 81 | POST | `/api/v1/platform/master/items/{id}/versions` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 84 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 86 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 88 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 89 | POST | `/api/v1/platform/master/items/{id}/versions/{versionId}/publish` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 90 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/rules` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 91 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/translations/{locale}` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 92 | GET | `/api/v1/platform/master/option-sets` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 93 | POST | `/api/v1/platform/master/option-sets` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 95 | PUT | `/api/v1/platform/master/option-sets/{id}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 96 | POST | `/api/v1/platform/master/option-sets/{id}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 98 | POST | `/api/v1/platform/master/option-sets/{id}/values` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 99 | PUT | `/api/v1/platform/master/option-sets/{id}/values/reorder` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 100 | PUT | `/api/v1/platform/master/option-sets/{id}/values/{valueId}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 101 | POST | `/api/v1/platform/master/option-sets/{id}/values/{valueId}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 102 | GET | `/api/v1/platform/master/reasons` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 103 | POST | `/api/v1/platform/master/reasons` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 104 | GET | `/api/v1/platform/master/templates` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 105 | POST | `/api/v1/platform/master/templates` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 107 | PUT | `/api/v1/platform/master/templates/{id}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 108 | POST | `/api/v1/platform/master/templates/{id}/retire` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 109 | POST | `/api/v1/platform/master/templates/{id}/versions` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 111 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/approve` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 112 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/categories` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 113 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/items` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 114 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/publish` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 115 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/reject` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=422,happy=404 |
| 117 | GET | `/api/v1/platform/overview` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 118 | GET | `/api/v1/platform/releases` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 119 | POST | `/api/v1/platform/releases` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 120 | POST | `/api/v1/platform/releases/{id}/approve` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 121 | POST | `/api/v1/platform/releases/{id}/deprecate` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 122 | POST | `/api/v1/platform/releases/{id}/publish` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 123 | POST | `/api/v1/platform/releases/{id}/submit` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 124 | POST | `/api/v1/platform/seed/default-checklist` | platform | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 125 | POST | `/api/v1/platform/users` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 126 | POST | `/api/v1/platform/users/{userId}/disable` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 127 | POST | `/api/v1/platform/users/{userId}/password-reset` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 128 | POST | `/api/v1/platform/users/{userId}/reactivate` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 129 | POST | `/api/v1/platform/users/{userId}/transfer` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 130 | GET | `/api/v1/platform/workshops` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,happy=200 |
| 131 | POST | `/api/v1/platform/workshops` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 132 | PUT | `/api/v1/platform/workshops/{id}` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 133 | POST | `/api/v1/platform/workshops/{id}/deactivate` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 134 | POST | `/api/v1/platform/workshops/{id}/reactivate` | platform | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | platform | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=200,unknown-id=404,happy=200 |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=200,unknown-id=404,happy=200 |
| 139 | POST | `/api/v1/reference/enums/{enumCode}` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 140 | PUT | `/api/v1/reference/enums/{enumCode}/reorder` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=400,malformed-empty=400 |
| 141 | PUT | `/api/v1/reference/enums/{enumCode}/{code}` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 142 | POST | `/api/v1/reference/enums/{enumCode}/{code}/publish` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 143 | POST | `/api/v1/reference/enums/{enumCode}/{code}/retire` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=404,unknown-id=404,happy=404 |
| 145 | POST | `/api/v1/reference/statuses/{statusType}` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 146 | PUT | `/api/v1/reference/statuses/{statusType}/reorder` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=400,malformed-empty=400 |
| 147 | PUT | `/api/v1/reference/statuses/{statusType}/{code}` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 148 | POST | `/api/v1/reference/statuses/{statusType}/{code}/publish` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 149 | POST | `/api/v1/reference/statuses/{statusType}/{code}/retire` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=404,unknown-id=404,happy=404 |
| 151 | PUT | `/api/v1/reference/transitions/{entity}` | authenticated/public | NO | NO | Q2: anon=401,wrong-role=400,malformed-empty=400 |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | authenticated/public | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=404,unknown-id=404,happy=404 |
| 153 | GET | `/api/v1/technician/jobs` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,happy=200,bad-pagination=400 |
| 154 | GET | `/api/v1/technician/jobs/{id}` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 155 | POST | `/api/v1/technician/jobs/{id}/accept` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 157 | POST | `/api/v1/technician/jobs/{id}/complete` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 158 | POST | `/api/v1/technician/jobs/{id}/decline` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 159 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 161 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/init` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 162 | DELETE | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 163 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 165 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=415 |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 167 | POST | `/api/v1/technician/jobs/{id}/signature` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 169 | POST | `/api/v1/technician/jobs/{id}/sync` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | techA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 172 | POST | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 174 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 175 | DELETE | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 177 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/complete` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 178 | PUT | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/content` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=415 |
| 179 | GET | `/api/v1/technician/notifications` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 180 | GET | `/api/v1/technician/notifications/paged` | techA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200,bad-pagination=200 |
| 181 | POST | `/api/v1/technician/notifications/{id}/read` | techA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 182 | GET | `/api/v1/workshop/dashboard` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 183 | GET | `/api/v1/workshop/delivery-channels` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 184 | GET | `/api/v1/workshop/jobs` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200,bad-pagination=400 |
| 185 | POST | `/api/v1/workshop/jobs` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 186 | GET | `/api/v1/workshop/jobs/counts` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 188 | PUT | `/api/v1/workshop/jobs/{id}` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 189 | PATCH | `/api/v1/workshop/jobs/{id}` | workshopA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 190 | POST | `/api/v1/workshop/jobs/{id}/acknowledge` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 191 | POST | `/api/v1/workshop/jobs/{id}/approve` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 192 | POST | `/api/v1/workshop/jobs/{id}/assign` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 194 | POST | `/api/v1/workshop/jobs/{id}/cancel` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 195 | POST | `/api/v1/workshop/jobs/{id}/close` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 196 | PUT | `/api/v1/workshop/jobs/{id}/consent` | workshopA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 199 | POST | `/api/v1/workshop/jobs/{id}/documents/{type}/retry` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404,bad-pagination=404 |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 203 | POST | `/api/v1/workshop/jobs/{id}/publish` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 206 | POST | `/api/v1/workshop/jobs/{id}/reject` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 207 | POST | `/api/v1/workshop/jobs/{id}/reopen` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 208 | POST | `/api/v1/workshop/jobs/{id}/reschedule` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 210 | POST | `/api/v1/workshop/jobs/{id}/revoke` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 211 | POST | `/api/v1/workshop/jobs/{id}/rotate-token` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 214 | POST | `/api/v1/workshop/jobs/{id}/unassign` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 215 | POST | `/api/v1/workshop/jobs/{id}/unpublish` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 217 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 218 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries/{deliveryId}/retry` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 220 | POST | `/api/v1/workshop/jobs/{jobId}/report/link` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 221 | POST | `/api/v1/workshop/jobs/{jobId}/report/link/revoke` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 223 | PUT | `/api/v1/workshop/jobs/{jobId}/report/pdf-download` | workshopA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 224 | POST | `/api/v1/workshop/jobs/{jobId}/report/retry` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=200 |
| 225 | GET | `/api/v1/workshop/legacy/jobs` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 226 | GET | `/api/v1/workshop/legacy/jobs/counts` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 228 | GET | `/api/v1/workshop/master/categories` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 229 | GET | `/api/v1/workshop/master/items` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 231 | GET | `/api/v1/workshop/notifications` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 232 | POST | `/api/v1/workshop/notifications/{id}/read` | workshopA | NO | NO | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 233 | GET | `/api/v1/workshop/staff` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 234 | POST | `/api/v1/workshop/technicians` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 235 | POST | `/api/v1/workshop/technicians/{userId}/disable` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 236 | POST | `/api/v1/workshop/technicians/{userId}/password-reset` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 237 | POST | `/api/v1/workshop/technicians/{userId}/reactivate` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=422 |
| 238 | GET | `/api/v1/workshop/template-versions/available` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=200 |
| 240 | GET | `/api/v1/workshop/templates` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 241 | POST | `/api/v1/workshop/templates` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 242 | GET | `/api/v1/workshop/templates/versions` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,happy=200 |
| 243 | GET | `/api/v1/workshop/templates/{id}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 244 | POST | `/api/v1/workshop/templates/{id}/clone` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 245 | PUT | `/api/v1/workshop/templates/{id}/draft` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=400 |
| 246 | POST | `/api/v1/workshop/templates/{id}/draft` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 248 | POST | `/api/v1/workshop/templates/{id}/publish` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 249 | POST | `/api/v1/workshop/templates/{id}/retire` | workshopA | YES (Wave B) | YES | Q2: anon=401,wrong-role=403,malformed-empty=404 |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=403,unknown-id=404,happy=404 |
| 252 | GET | `/api/v1/workshops/{workshopId}` | workshopA | YES (AUDIT.1 GET) | n/a-read | Q2: anon=401,wrong-role=200,unknown-id=404,happy=200 |

## Undocumented public ops (in code, not in api-docs)

- GET /r/{token}, /r/{token}/pdf, /r/{token}/photo/{id}, /r/{token}/video/{id}, /r/{token}/vehicle-photo, /r/unavailable (+ /report/* aliases) — happy paths executed in FULLFLOW E17/E22 + AUDIT.2 B-JOBA-PUBLIC* (200/404 lifecycle), DB-asserted via platform_public_links.

Wave B happy-path ops (heuristic path match): 82 rows flagged.
