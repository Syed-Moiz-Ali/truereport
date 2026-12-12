# API-RESULTS — executed cases per endpoint (Q2 driver)

Driver: tools/qa/audit/q2_driver.py · Raw pairs: evidence/Q2/cases.jsonl (redacted). Happy-path executed for GETs; mutating happy paths covered by FULLFLOW.1 evidence + malformed/wrong-role here (no mass-create pollution).

Total cases: 822 · Verdicts: {'PASS': 732, 'CHECK': 51, 'SKIPPED': 5, 'FAIL-200-wrong-role': 10, 'INFO-public': 5, 'CHECK-200': 3, 'CHECK-200-accepted-empty-body': 10, 'CHECK-422': 4, 'CHECK-500-accepted-empty-body': 1, 'CHECK-404': 1}

| # | Method | Path | Case | Status | Verdict | ms | Schema/Note |
|---|---|---|---|---|---|---|---|
| 1 | POST | `/api/v1/auth/2fa/confirm` | anon | 401 | PASS | 4 |  |
| 1 | POST | `/api/v1/auth/2fa/confirm` | wrong-role:techA | 403 | PASS | 6 |  |
| 1 | POST | `/api/v1/auth/2fa/confirm` | malformed-empty:platform | 409 | PASS | 8 |  |
| 2 | POST | `/api/v1/auth/2fa/enroll` | anon | 401 | PASS | 23 |  |
| 2 | POST | `/api/v1/auth/2fa/enroll` | wrong-role:techA | 403 | PASS | 16 |  |
| 2 | POST | `/api/v1/auth/2fa/enroll` | malformed-empty:platform | 409 | PASS | 18 |  |
| 3 | POST | `/api/v1/auth/2fa/recovery-codes` | anon | 401 | PASS | 12 |  |
| 3 | POST | `/api/v1/auth/2fa/recovery-codes` | wrong-role:techA | 403 | PASS | 2 |  |
| 3 | POST | `/api/v1/auth/2fa/recovery-codes` | malformed-empty:platform | 409 | PASS | 17 |  |
| 4 | POST | `/api/v1/auth/2fa/verify` | anon | 400 | CHECK(400) | 4 |  |
| 4 | POST | `/api/v1/auth/2fa/verify` | wrong-role:techA | 400 | PASS | 3 |  |
| 4 | POST | `/api/v1/auth/2fa/verify` | malformed-empty:platform | 400 | PASS | 3 |  |
| 5 | POST | `/api/v1/auth/change-password` | anon | 401 | PASS | 2 |  |
| 5 | POST | `/api/v1/auth/change-password` | wrong-role:techA | 400 | PASS | 18 |  |
| 5 | POST | `/api/v1/auth/change-password` | malformed-empty:platform | 400 | PASS | 15 |  |
| 6 | POST | `/api/v1/auth/login` | anon | 400 | CHECK(400) | 15 |  |
| 6 | POST | `/api/v1/auth/login` | wrong-role:techA | 400 | PASS | 4 |  |
| 6 | POST | `/api/v1/auth/login` | malformed-empty:platform | 400 | PASS | 2 |  |
| 7 | POST | `/api/v1/auth/logout` | anon | 401 | PASS | 23 |  |
| 7 | POST | `/api/v1/auth/logout` | wrong-role:SKIPPED-logout | - | SKIPPED | 0 | any authenticated role may log out; covered in FULLFLOW P1.11 |
| 7 | POST | `/api/v1/auth/logout` | malformed-empty:SKIPPED-logout | - | SKIPPED | 0 | would invalidate driver session; logout semantics covered in FULLFLOW P1.11 |
| 8 | POST | `/api/v1/auth/logout-all` | anon | 401 | PASS | 16 |  |
| 8 | POST | `/api/v1/auth/logout-all` | wrong-role:SKIPPED-logout | - | SKIPPED | 0 | any authenticated role may log out; covered in FULLFLOW P1.11 |
| 8 | POST | `/api/v1/auth/logout-all` | malformed-empty:SKIPPED-logout | - | SKIPPED | 0 | would invalidate driver session; logout semantics covered in FULLFLOW P1.11 |
| 9 | GET | `/api/v1/auth/me` | anon | 401 | PASS | 17 |  |
| 9 | GET | `/api/v1/auth/me` | wrong-role:techA | 200 | FAIL-200-wrong-role | 9 |  |
| 9 | GET | `/api/v1/auth/me` | happy:platform | 200 | PASS | 28 | object keys=2 schemaProps=2 missingInResp=0 |
| 10 | POST | `/api/v1/auth/refresh` | anon | 400 | CHECK(400) | 2 |  |
| 10 | POST | `/api/v1/auth/refresh` | wrong-role:techA | 400 | PASS | 23 |  |
| 10 | POST | `/api/v1/auth/refresh` | malformed-empty:platform | 400 | PASS | 18 |  |
| 11 | POST | `/api/v1/delivery/webhooks/{provider}` | anon | 400 | CHECK(400) | 27 |  |
| 11 | POST | `/api/v1/delivery/webhooks/{provider}` | wrong-role:techA | 400 | PASS | 16 |  |
| 11 | POST | `/api/v1/delivery/webhooks/{provider}` | malformed-empty:platform | 400 | PASS | 16 |  |
| 12 | GET | `/api/v1/i18n/languages` | anon | 200 | INFO-public | 18 |  |
| 12 | GET | `/api/v1/i18n/languages` | wrong-role:techA | 200 | FAIL-200-wrong-role | 30 |  |
| 12 | GET | `/api/v1/i18n/languages` | happy:platform | 200 | PASS | 4 | array len=5 |
| 13 | GET | `/api/v1/i18n/me` | anon | 401 | PASS | 24 |  |
| 13 | GET | `/api/v1/i18n/me` | wrong-role:techA | 200 | FAIL-200-wrong-role | 23 |  |
| 13 | GET | `/api/v1/i18n/me` | happy:platform | 200 | PASS | 30 | object keys=3 schemaProps=3 missingInResp=0 |
| 14 | PUT | `/api/v1/i18n/me` | anon | 401 | PASS | 2 |  |
| 14 | PUT | `/api/v1/i18n/me` | wrong-role:techA | 422 | PASS | 30 |  |
| 14 | PUT | `/api/v1/i18n/me` | malformed-empty:platform | 422 | PASS | 7 |  |
| 15 | GET | `/api/v1/i18n/ui-messages/bundle` | anon | 200 | INFO-public | 4 |  |
| 15 | GET | `/api/v1/i18n/ui-messages/bundle` | wrong-role:techA | 200 | FAIL-200-wrong-role | 30 |  |
| 15 | GET | `/api/v1/i18n/ui-messages/bundle` | happy:platform | 200 | PASS | 25 | object keys=7 schemaProps=7 missingInResp=0 |
| 16 | GET | `/api/v1/i18n/ui-messages/manifest` | anon | 200 | INFO-public | 47 |  |
| 16 | GET | `/api/v1/i18n/ui-messages/manifest` | wrong-role:techA | 200 | FAIL-200-wrong-role | 31 |  |
| 16 | GET | `/api/v1/i18n/ui-messages/manifest` | happy:platform | 200 | PASS | 36 | object keys=4 schemaProps=4 missingInResp=0 |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | anon | 200 | INFO-public | 25 |  |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | wrong-role:techA | 200 | FAIL-200-wrong-role | 23 |  |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | unknown-id | 404 | PASS | 27 |  |
| 17 | GET | `/api/v1/i18n/ui-messages/{client}/bundle` | happy:platform | 200 | PASS | 17 | object keys=7 schemaProps=7 missingInResp=0 |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | anon | 200 | INFO-public | 12 |  |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | wrong-role:techA | 200 | FAIL-200-wrong-role | 26 |  |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | unknown-id | 404 | PASS | 19 |  |
| 18 | GET | `/api/v1/i18n/ui-messages/{client}/manifest` | happy:platform | 200 | PASS | 24 | object keys=4 schemaProps=4 missingInResp=0 |
| 19 | GET | `/api/v1/platform/audit-events` | anon | 401 | PASS | 22 |  |
| 19 | GET | `/api/v1/platform/audit-events` | wrong-role:techA | 403 | PASS | 3 |  |
| 19 | GET | `/api/v1/platform/audit-events` | happy:platform | 200 | PASS | 40 | object |
| 19 | GET | `/api/v1/platform/audit-events` | bad-pagination | 400 | PASS | 28 |  |
| 20 | GET | `/api/v1/platform/audit-events/export` | anon | 401 | PASS | 3 |  |
| 20 | GET | `/api/v1/platform/audit-events/export` | wrong-role:techA | 403 | PASS | 23 |  |
| 20 | GET | `/api/v1/platform/audit-events/export` | happy:platform | 200 | PASS | 47 | string |
| 21 | GET | `/api/v1/platform/config-health` | anon | 401 | PASS | 14 |  |
| 21 | GET | `/api/v1/platform/config-health` | wrong-role:techA | 403 | PASS | 16 |  |
| 21 | GET | `/api/v1/platform/config-health` | happy:platform | 200 | PASS | 240 | object keys=2 schemaProps=2 missingInResp=0 |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | anon | 401 | PASS | 1 |  |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | wrong-role:techA | 403 | PASS | 1 |  |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | unknown-id | 200 | CHECK-200 | 234 |  |
| 22 | GET | `/api/v1/platform/config-health/{entityType}` | happy:platform | 200 | PASS | 250 | object keys=2 schemaProps=2 missingInResp=0 |
| 23 | GET | `/api/v1/platform/dashboard` | anon | 401 | PASS | 20 |  |
| 23 | GET | `/api/v1/platform/dashboard` | wrong-role:techA | 403 | PASS | 2 |  |
| 23 | GET | `/api/v1/platform/dashboard` | happy:platform | 200 | PASS | 17 | object keys=15 schemaProps=15 missingInResp=0 |
| 24 | GET | `/api/v1/platform/deliveries` | anon | 401 | PASS | 2 |  |
| 24 | GET | `/api/v1/platform/deliveries` | wrong-role:techA | 403 | PASS | 12 |  |
| 24 | GET | `/api/v1/platform/deliveries` | happy:platform | 200 | PASS | 18 | array len=1 |
| 25 | GET | `/api/v1/platform/document-types` | anon | 401 | PASS | 2 |  |
| 25 | GET | `/api/v1/platform/document-types` | wrong-role:techA | 403 | PASS | 26 |  |
| 25 | GET | `/api/v1/platform/document-types` | happy:platform | 200 | PASS | 24 | array len=7 |
| 26 | POST | `/api/v1/platform/document-types` | anon | 401 | PASS | 22 |  |
| 26 | POST | `/api/v1/platform/document-types` | wrong-role:techA | 403 | PASS | 2 |  |
| 26 | POST | `/api/v1/platform/document-types` | malformed-empty:platform | 422 | PASS | 6 |  |
| 27 | PUT | `/api/v1/platform/document-types/reorder` | anon | 401 | PASS | 2 |  |
| 27 | PUT | `/api/v1/platform/document-types/reorder` | wrong-role:techA | 403 | PASS | 3 |  |
| 27 | PUT | `/api/v1/platform/document-types/reorder` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 31 |  |
| 28 | PUT | `/api/v1/platform/document-types/{id}` | anon | 401 | PASS | 19 |  |
| 28 | PUT | `/api/v1/platform/document-types/{id}` | wrong-role:techA | 403 | PASS | 2 |  |
| 28 | PUT | `/api/v1/platform/document-types/{id}` | malformed-empty:platform | 404 | PASS | 22 |  |
| 29 | POST | `/api/v1/platform/document-types/{id}/retire` | anon | 401 | PASS | 6 |  |
| 29 | POST | `/api/v1/platform/document-types/{id}/retire` | wrong-role:techA | 403 | PASS | 2 |  |
| 29 | POST | `/api/v1/platform/document-types/{id}/retire` | malformed-empty:platform | 404 | PASS | 18 |  |
| 30 | GET | `/api/v1/platform/hierarchy` | anon | 401 | PASS | 2 |  |
| 30 | GET | `/api/v1/platform/hierarchy` | wrong-role:techA | 403 | PASS | 2 |  |
| 30 | GET | `/api/v1/platform/hierarchy` | happy:platform | 200 | PASS | 99 | object keys=3 schemaProps=3 missingInResp=0 |
| 31 | POST | `/api/v1/platform/i18n/content/backfill` | anon | 401 | PASS | 16 |  |
| 31 | POST | `/api/v1/platform/i18n/content/backfill` | wrong-role:techA | 403 | PASS | 17 |  |
| 31 | POST | `/api/v1/platform/i18n/content/backfill` | malformed-empty:SKIPPED-logout | - | SKIPPED | 0 | would invalidate driver session; logout semantics covered in FULLFLOW P1.11 |
| 32 | GET | `/api/v1/platform/i18n/content/coverage` | anon | 401 | PASS | 15 |  |
| 32 | GET | `/api/v1/platform/i18n/content/coverage` | wrong-role:techA | 403 | PASS | 15 |  |
| 32 | GET | `/api/v1/platform/i18n/content/coverage` | happy:platform | 422 | CHECK(422) | 18 | - |
| 33 | GET | `/api/v1/platform/i18n/content/jobs/failed` | anon | 401 | PASS | 3 |  |
| 33 | GET | `/api/v1/platform/i18n/content/jobs/failed` | wrong-role:techA | 403 | PASS | 12 |  |
| 33 | GET | `/api/v1/platform/i18n/content/jobs/failed` | happy:platform | 200 | PASS | 19 | array len=0 |
| 34 | POST | `/api/v1/platform/i18n/content/jobs/retry` | anon | 401 | PASS | 12 |  |
| 34 | POST | `/api/v1/platform/i18n/content/jobs/retry` | wrong-role:techA | 403 | PASS | 2 |  |
| 34 | POST | `/api/v1/platform/i18n/content/jobs/retry` | malformed-empty:platform | 422 | PASS | 14 |  |
| 35 | GET | `/api/v1/platform/i18n/content/languages` | anon | 401 | PASS | 13 |  |
| 35 | GET | `/api/v1/platform/i18n/content/languages` | wrong-role:techA | 403 | PASS | 16 |  |
| 35 | GET | `/api/v1/platform/i18n/content/languages` | happy:platform | 200 | PASS | 4 | array len=4 |
| 36 | GET | `/api/v1/platform/i18n/content/review` | anon | 401 | PASS | 2 |  |
| 36 | GET | `/api/v1/platform/i18n/content/review` | wrong-role:techA | 403 | PASS | 28 |  |
| 36 | GET | `/api/v1/platform/i18n/content/review` | happy:platform | 200 | PASS | 5 | array len=0 |
| 36 | GET | `/api/v1/platform/i18n/content/review` | bad-pagination | 400 | PASS | 29 |  |
| 37 | POST | `/api/v1/platform/i18n/content/review/approve-selected` | anon | 401 | PASS | 2 |  |
| 37 | POST | `/api/v1/platform/i18n/content/review/approve-selected` | wrong-role:techA | 403 | PASS | 25 |  |
| 37 | POST | `/api/v1/platform/i18n/content/review/approve-selected` | malformed-empty:platform | 422 | PASS | 7 |  |
| 38 | POST | `/api/v1/platform/i18n/content/review/bulk-approve` | anon | 401 | PASS | 24 |  |
| 38 | POST | `/api/v1/platform/i18n/content/review/bulk-approve` | wrong-role:techA | 403 | PASS | 16 |  |
| 38 | POST | `/api/v1/platform/i18n/content/review/bulk-approve` | malformed-empty:platform | 422 | PASS | 22 |  |
| 39 | GET | `/api/v1/platform/i18n/content/review/summary` | anon | 401 | PASS | 25 |  |
| 39 | GET | `/api/v1/platform/i18n/content/review/summary` | wrong-role:techA | 403 | PASS | 17 |  |
| 39 | GET | `/api/v1/platform/i18n/content/review/summary` | happy:platform | 200 | PASS | 53 | object keys=6 schemaProps=4 missingInResp=4 |
| 40 | GET | `/api/v1/platform/i18n/content/units` | anon | 401 | PASS | 1 |  |
| 40 | GET | `/api/v1/platform/i18n/content/units` | wrong-role:techA | 403 | PASS | 21 |  |
| 40 | GET | `/api/v1/platform/i18n/content/units` | happy:platform | 422 | CHECK(422) | 4 | - |
| 40 | GET | `/api/v1/platform/i18n/content/units` | bad-pagination | 422 | CHECK-422 | 28 |  |
| 41 | PUT | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | anon | 401 | PASS | 2 |  |
| 41 | PUT | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | wrong-role:techA | 403 | PASS | 12 |  |
| 41 | PUT | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | malformed-empty:platform | 422 | PASS | 21 |  |
| 42 | DELETE | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | anon | 401 | PASS | 25 |  |
| 42 | DELETE | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | wrong-role:techA | 403 | PASS | 15 |  |
| 42 | DELETE | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}` | malformed-empty:platform | 422 | PASS | 19 |  |
| 43 | POST | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}/review` | anon | 401 | PASS | 11 |  |
| 43 | POST | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}/review` | wrong-role:techA | 403 | PASS | 16 |  |
| 43 | POST | `/api/v1/platform/i18n/content/{entityType}/{entityId}/{field}/review` | malformed-empty:platform | 422 | PASS | 19 |  |
| 44 | GET | `/api/v1/platform/i18n/coverage` | anon | 401 | PASS | 11 |  |
| 44 | GET | `/api/v1/platform/i18n/coverage` | wrong-role:techA | 403 | PASS | 2 |  |
| 44 | GET | `/api/v1/platform/i18n/coverage` | happy:platform | 422 | CHECK(422) | 17 | - |
| 45 | GET | `/api/v1/platform/i18n/glossary` | anon | 401 | PASS | 13 |  |
| 45 | GET | `/api/v1/platform/i18n/glossary` | wrong-role:techA | 403 | PASS | 2 |  |
| 45 | GET | `/api/v1/platform/i18n/glossary` | happy:platform | 200 | PASS | 17 | array len=0 |
| 46 | POST | `/api/v1/platform/i18n/glossary` | anon | 401 | PASS | 26 |  |
| 46 | POST | `/api/v1/platform/i18n/glossary` | wrong-role:techA | 403 | PASS | 16 |  |
| 46 | POST | `/api/v1/platform/i18n/glossary` | malformed-empty:platform | 422 | PASS | 5 |  |
| 47 | PUT | `/api/v1/platform/i18n/glossary/{id}` | anon | 401 | PASS | 2 |  |
| 47 | PUT | `/api/v1/platform/i18n/glossary/{id}` | wrong-role:techA | 403 | PASS | 2 |  |
| 47 | PUT | `/api/v1/platform/i18n/glossary/{id}` | malformed-empty:platform | 404 | PASS | 25 |  |
| 48 | DELETE | `/api/v1/platform/i18n/glossary/{id}` | anon | 401 | PASS | 12 |  |
| 48 | DELETE | `/api/v1/platform/i18n/glossary/{id}` | wrong-role:techA | 403 | PASS | 16 |  |
| 48 | DELETE | `/api/v1/platform/i18n/glossary/{id}` | malformed-empty:platform | 404 | PASS | 17 |  |
| 49 | GET | `/api/v1/platform/i18n/languages` | anon | 401 | PASS | 14 |  |
| 49 | GET | `/api/v1/platform/i18n/languages` | wrong-role:techA | 403 | PASS | 2 |  |
| 49 | GET | `/api/v1/platform/i18n/languages` | happy:platform | 200 | PASS | 15 | array len=5 |
| 50 | POST | `/api/v1/platform/i18n/languages` | anon | 401 | PASS | 14 |  |
| 50 | POST | `/api/v1/platform/i18n/languages` | wrong-role:techA | 403 | PASS | 16 |  |
| 50 | POST | `/api/v1/platform/i18n/languages` | malformed-empty:platform | 422 | PASS | 17 |  |
| 51 | GET | `/api/v1/platform/i18n/languages/catalog` | anon | 401 | PASS | 13 |  |
| 51 | GET | `/api/v1/platform/i18n/languages/catalog` | wrong-role:techA | 403 | PASS | 16 |  |
| 51 | GET | `/api/v1/platform/i18n/languages/catalog` | happy:platform | 200 | PASS | 18 | array len=45 |
| 52 | DELETE | `/api/v1/platform/i18n/languages/{code}` | anon | 401 | PASS | 29 |  |
| 52 | DELETE | `/api/v1/platform/i18n/languages/{code}` | wrong-role:techA | 403 | PASS | 13 |  |
| 52 | DELETE | `/api/v1/platform/i18n/languages/{code}` | malformed-empty:platform | 422 | PASS | 3 |  |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | anon | 401 | PASS | 1 |  |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | wrong-role:techA | 403 | PASS | 27 |  |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | unknown-id | 200 | CHECK-200 | 17 |  |
| 53 | GET | `/api/v1/platform/i18n/languages/{code}/apps` | happy:platform | 200 | PASS | 16 | array len=4 |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | anon | 401 | PASS | 15 |  |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | wrong-role:techA | 403 | PASS | 15 |  |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | unknown-id | 422 | CHECK-422 | 18 |  |
| 54 | GET | `/api/v1/platform/i18n/languages/{code}/backlog` | happy:platform | 200 | PASS | 21 | object keys=5 schemaProps=5 missingInResp=0 |
| 55 | POST | `/api/v1/platform/i18n/languages/{code}/go-live` | anon | 401 | PASS | 20 |  |
| 55 | POST | `/api/v1/platform/i18n/languages/{code}/go-live` | wrong-role:techA | 403 | PASS | 2 |  |
| 55 | POST | `/api/v1/platform/i18n/languages/{code}/go-live` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 19 |  |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | anon | 401 | PASS | 24 |  |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | wrong-role:techA | 403 | PASS | 2 |  |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | unknown-id | 422 | CHECK-422 | 16 |  |
| 56 | GET | `/api/v1/platform/i18n/languages/{code}/readiness` | happy:platform | 200 | PASS | 31 | object keys=10 schemaProps=10 missingInResp=0 |
| 57 | PUT | `/api/v1/platform/i18n/translations` | anon | 401 | PASS | 2 |  |
| 57 | PUT | `/api/v1/platform/i18n/translations` | wrong-role:techA | 403 | PASS | 27 |  |
| 57 | PUT | `/api/v1/platform/i18n/translations` | malformed-empty:platform | 422 | PASS | 4 |  |
| 58 | GET | `/api/v1/platform/master/categories` | anon | 401 | PASS | 26 |  |
| 58 | GET | `/api/v1/platform/master/categories` | wrong-role:techA | 403 | PASS | 16 |  |
| 58 | GET | `/api/v1/platform/master/categories` | happy:platform | 200 | PASS | 15 | array len=8 |
| 59 | POST | `/api/v1/platform/master/categories` | anon | 401 | PASS | 15 |  |
| 59 | POST | `/api/v1/platform/master/categories` | wrong-role:techA | 403 | PASS | 16 |  |
| 59 | POST | `/api/v1/platform/master/categories` | malformed-empty:platform | 422 | PASS | 5 |  |
| 60 | PUT | `/api/v1/platform/master/categories/reorder` | anon | 401 | PASS | 25 |  |
| 60 | PUT | `/api/v1/platform/master/categories/reorder` | wrong-role:techA | 403 | PASS | 16 |  |
| 60 | PUT | `/api/v1/platform/master/categories/reorder` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 31 |  |
| 61 | PUT | `/api/v1/platform/master/categories/{id}` | anon | 401 | PASS | 2 |  |
| 61 | PUT | `/api/v1/platform/master/categories/{id}` | wrong-role:techA | 403 | PASS | 15 |  |
| 61 | PUT | `/api/v1/platform/master/categories/{id}` | malformed-empty:platform | 404 | PASS | 19 |  |
| 62 | POST | `/api/v1/platform/master/categories/{id}/retire` | anon | 401 | PASS | 12 |  |
| 62 | POST | `/api/v1/platform/master/categories/{id}/retire` | wrong-role:techA | 403 | PASS | 16 |  |
| 62 | POST | `/api/v1/platform/master/categories/{id}/retire` | malformed-empty:platform | 404 | PASS | 26 |  |
| 63 | GET | `/api/v1/platform/master/dropdowns` | anon | 401 | PASS | 21 |  |
| 63 | GET | `/api/v1/platform/master/dropdowns` | wrong-role:techA | 403 | PASS | 2 |  |
| 63 | GET | `/api/v1/platform/master/dropdowns` | happy:platform | 200 | PASS | 20 | array len=0 |
| 64 | POST | `/api/v1/platform/master/dropdowns` | anon | 401 | PASS | 25 |  |
| 64 | POST | `/api/v1/platform/master/dropdowns` | wrong-role:techA | 403 | PASS | 16 |  |
| 64 | POST | `/api/v1/platform/master/dropdowns` | malformed-empty:platform | 400 | PASS | 16 |  |
| 65 | POST | `/api/v1/platform/master/dropdowns/{id}/values` | anon | 401 | PASS | 15 |  |
| 65 | POST | `/api/v1/platform/master/dropdowns/{id}/values` | wrong-role:techA | 403 | PASS | 16 |  |
| 65 | POST | `/api/v1/platform/master/dropdowns/{id}/values` | malformed-empty:platform | 400 | PASS | 16 |  |
| 66 | GET | `/api/v1/platform/master/equipment` | anon | 401 | PASS | 13 |  |
| 66 | GET | `/api/v1/platform/master/equipment` | wrong-role:techA | 403 | PASS | 16 |  |
| 66 | GET | `/api/v1/platform/master/equipment` | happy:platform | 200 | PASS | 13 | array len=14 |
| 67 | POST | `/api/v1/platform/master/equipment` | anon | 401 | PASS | 2 |  |
| 67 | POST | `/api/v1/platform/master/equipment` | wrong-role:techA | 403 | PASS | 1 |  |
| 67 | POST | `/api/v1/platform/master/equipment` | malformed-empty:platform | 400 | PASS | 16 |  |
| 68 | GET | `/api/v1/platform/master/guide-images` | anon | 401 | PASS | 14 |  |
| 68 | GET | `/api/v1/platform/master/guide-images` | wrong-role:techA | 403 | PASS | 17 |  |
| 68 | GET | `/api/v1/platform/master/guide-images` | happy:platform | 200 | PASS | 18 | array len=1 |
| 69 | POST | `/api/v1/platform/master/guide-images` | anon | 401 | PASS | 12 |  |
| 69 | POST | `/api/v1/platform/master/guide-images` | wrong-role:techA | 403 | PASS | 2 |  |
| 69 | POST | `/api/v1/platform/master/guide-images` | malformed-empty:platform | 500 | CHECK-500-accepted-empty-body | 28 |  |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | anon | 401 | PASS | 13 |  |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | wrong-role:techA | 403 | PASS | 16 |  |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | unknown-id | 404 | PASS | 19 |  |
| 70 | GET | `/api/v1/platform/master/guide-images/{id}/content` | happy:platform | 404 | CHECK(404) | 30 | - |
| 71 | POST | `/api/v1/platform/master/guide-images/{id}/retire` | anon | 401 | PASS | 12 |  |
| 71 | POST | `/api/v1/platform/master/guide-images/{id}/retire` | wrong-role:techA | 403 | PASS | 16 |  |
| 71 | POST | `/api/v1/platform/master/guide-images/{id}/retire` | malformed-empty:platform | 404 | PASS | 20 |  |
| 72 | GET | `/api/v1/platform/master/items` | anon | 401 | PASS | 26 |  |
| 72 | GET | `/api/v1/platform/master/items` | wrong-role:techA | 403 | PASS | 16 |  |
| 72 | GET | `/api/v1/platform/master/items` | happy:platform | 200 | PASS | 119 | array len=33 |
| 73 | POST | `/api/v1/platform/master/items` | anon | 401 | PASS | 22 |  |
| 73 | POST | `/api/v1/platform/master/items` | wrong-role:techA | 403 | PASS | 2 |  |
| 73 | POST | `/api/v1/platform/master/items` | malformed-empty:platform | 400 | PASS | 13 |  |
| 74 | PUT | `/api/v1/platform/master/items/reorder` | anon | 401 | PASS | 2 |  |
| 74 | PUT | `/api/v1/platform/master/items/reorder` | wrong-role:techA | 403 | PASS | 13 |  |
| 74 | PUT | `/api/v1/platform/master/items/reorder` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 4 |  |
| 75 | GET | `/api/v1/platform/master/items/{id}` | anon | 401 | PASS | 11 |  |
| 75 | GET | `/api/v1/platform/master/items/{id}` | wrong-role:techA | 403 | PASS | 16 |  |
| 75 | GET | `/api/v1/platform/master/items/{id}` | unknown-id | 404 | PASS | 6 |  |
| 75 | GET | `/api/v1/platform/master/items/{id}` | happy:platform | 404 | CHECK(404) | 31 | - |
| 76 | POST | `/api/v1/platform/master/items/{id}/draft` | anon | 401 | PASS | 25 |  |
| 76 | POST | `/api/v1/platform/master/items/{id}/draft` | wrong-role:techA | 403 | PASS | 15 |  |
| 76 | POST | `/api/v1/platform/master/items/{id}/draft` | malformed-empty:platform | 404 | PASS | 25 |  |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | anon | 401 | PASS | 2 |  |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | wrong-role:techA | 403 | PASS | 20 |  |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | unknown-id | 404 | PASS | 4 |  |
| 77 | GET | `/api/v1/platform/master/items/{id}/metadata` | happy:platform | 404 | CHECK(404) | 29 | - |
| 78 | PUT | `/api/v1/platform/master/items/{id}/metadata` | anon | 401 | PASS | 13 |  |
| 78 | PUT | `/api/v1/platform/master/items/{id}/metadata` | wrong-role:techA | 403 | PASS | 2 |  |
| 78 | PUT | `/api/v1/platform/master/items/{id}/metadata` | malformed-empty:platform | 404 | PASS | 8 |  |
| 79 | POST | `/api/v1/platform/master/items/{id}/retire` | anon | 401 | PASS | 21 |  |
| 79 | POST | `/api/v1/platform/master/items/{id}/retire` | wrong-role:techA | 403 | PASS | 2 |  |
| 79 | POST | `/api/v1/platform/master/items/{id}/retire` | malformed-empty:platform | 404 | PASS | 18 |  |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | anon | 401 | PASS | 26 |  |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | wrong-role:techA | 403 | PASS | 16 |  |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | unknown-id | 404 | PASS | 18 |  |
| 80 | GET | `/api/v1/platform/master/items/{id}/versions` | happy:platform | 404 | CHECK(404) | 4 | - |
| 81 | POST | `/api/v1/platform/master/items/{id}/versions` | anon | 401 | PASS | 2 |  |
| 81 | POST | `/api/v1/platform/master/items/{id}/versions` | wrong-role:techA | 403 | PASS | 23 |  |
| 81 | POST | `/api/v1/platform/master/items/{id}/versions` | malformed-empty:platform | 404 | PASS | 20 |  |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | anon | 401 | PASS | 2 |  |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | wrong-role:techA | 403 | PASS | 25 |  |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | unknown-id | 404 | PASS | 19 |  |
| 82 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/config` | happy:platform | 404 | CHECK(404) | 14 | - |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | anon | 401 | PASS | 13 |  |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | wrong-role:techA | 403 | PASS | 2 |  |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | unknown-id | 404 | PASS | 5 |  |
| 83 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | happy:platform | 404 | CHECK(404) | 27 | - |
| 84 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | anon | 401 | PASS | 13 |  |
| 84 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | wrong-role:techA | 403 | PASS | 2 |  |
| 84 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/evidence-rules` | malformed-empty:platform | 404 | PASS | 21 |  |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | anon | 401 | PASS | 23 |  |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | wrong-role:techA | 403 | PASS | 2 |  |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | unknown-id | 404 | PASS | 6 |  |
| 85 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | happy:platform | 404 | CHECK(404) | 4 | - |
| 86 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | anon | 401 | PASS | 19 |  |
| 86 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | wrong-role:techA | 403 | PASS | 15 |  |
| 86 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/issue-fields` | malformed-empty:platform | 404 | PASS | 20 |  |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | anon | 401 | PASS | 26 |  |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | wrong-role:techA | 403 | PASS | 2 |  |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | unknown-id | 404 | PASS | 16 |  |
| 87 | GET | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | happy:platform | 404 | CHECK(404) | 15 | - |
| 88 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | anon | 401 | PASS | 13 |  |
| 88 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | wrong-role:techA | 403 | PASS | 16 |  |
| 88 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/measurement-bands` | malformed-empty:platform | 404 | PASS | 19 |  |
| 89 | POST | `/api/v1/platform/master/items/{id}/versions/{versionId}/publish` | anon | 401 | PASS | 28 |  |
| 89 | POST | `/api/v1/platform/master/items/{id}/versions/{versionId}/publish` | wrong-role:techA | 403 | PASS | 3 |  |
| 89 | POST | `/api/v1/platform/master/items/{id}/versions/{versionId}/publish` | malformed-empty:platform | 404 | PASS | 29 |  |
| 90 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/rules` | anon | 401 | PASS | 2 |  |
| 90 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/rules` | wrong-role:techA | 403 | PASS | 24 |  |
| 90 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/rules` | malformed-empty:platform | 400 | PASS | 3 |  |
| 91 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/translations/{locale}` | anon | 401 | PASS | 13 |  |
| 91 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/translations/{locale}` | wrong-role:techA | 403 | PASS | 16 |  |
| 91 | PUT | `/api/v1/platform/master/items/{id}/versions/{versionId}/translations/{locale}` | malformed-empty:platform | 400 | PASS | 17 |  |
| 92 | GET | `/api/v1/platform/master/option-sets` | anon | 401 | PASS | 14 |  |
| 92 | GET | `/api/v1/platform/master/option-sets` | wrong-role:techA | 403 | PASS | 16 |  |
| 92 | GET | `/api/v1/platform/master/option-sets` | happy:platform | 200 | PASS | 247 | array len=32 |
| 93 | POST | `/api/v1/platform/master/option-sets` | anon | 401 | PASS | 18 |  |
| 93 | POST | `/api/v1/platform/master/option-sets` | wrong-role:techA | 403 | PASS | 16 |  |
| 93 | POST | `/api/v1/platform/master/option-sets` | malformed-empty:platform | 422 | PASS | 27 |  |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | anon | 401 | PASS | 2 |  |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | wrong-role:techA | 403 | PASS | 18 |  |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | unknown-id | 404 | PASS | 5 |  |
| 94 | GET | `/api/v1/platform/master/option-sets/{id}` | happy:platform | 404 | CHECK(404) | 14 | - |
| 95 | PUT | `/api/v1/platform/master/option-sets/{id}` | anon | 401 | PASS | 12 |  |
| 95 | PUT | `/api/v1/platform/master/option-sets/{id}` | wrong-role:techA | 403 | PASS | 16 |  |
| 95 | PUT | `/api/v1/platform/master/option-sets/{id}` | malformed-empty:platform | 404 | PASS | 24 |  |
| 96 | POST | `/api/v1/platform/master/option-sets/{id}/retire` | anon | 401 | PASS | 23 |  |
| 96 | POST | `/api/v1/platform/master/option-sets/{id}/retire` | wrong-role:techA | 403 | PASS | 20 |  |
| 96 | POST | `/api/v1/platform/master/option-sets/{id}/retire` | malformed-empty:platform | 404 | PASS | 7 |  |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | anon | 401 | PASS | 21 |  |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | wrong-role:techA | 403 | PASS | 14 |  |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | unknown-id | 404 | PASS | 18 |  |
| 97 | GET | `/api/v1/platform/master/option-sets/{id}/values` | happy:platform | 404 | CHECK(404) | 15 | - |
| 98 | POST | `/api/v1/platform/master/option-sets/{id}/values` | anon | 401 | PASS | 13 |  |
| 98 | POST | `/api/v1/platform/master/option-sets/{id}/values` | wrong-role:techA | 403 | PASS | 2 |  |
| 98 | POST | `/api/v1/platform/master/option-sets/{id}/values` | malformed-empty:platform | 404 | PASS | 18 |  |
| 99 | PUT | `/api/v1/platform/master/option-sets/{id}/values/reorder` | anon | 401 | PASS | 11 |  |
| 99 | PUT | `/api/v1/platform/master/option-sets/{id}/values/reorder` | wrong-role:techA | 403 | PASS | 3 |  |
| 99 | PUT | `/api/v1/platform/master/option-sets/{id}/values/reorder` | malformed-empty:platform | 404 | PASS | 9 |  |
| 100 | PUT | `/api/v1/platform/master/option-sets/{id}/values/{valueId}` | anon | 401 | PASS | 19 |  |
| 100 | PUT | `/api/v1/platform/master/option-sets/{id}/values/{valueId}` | wrong-role:techA | 403 | PASS | 16 |  |
| 100 | PUT | `/api/v1/platform/master/option-sets/{id}/values/{valueId}` | malformed-empty:platform | 404 | PASS | 9 |  |
| 101 | POST | `/api/v1/platform/master/option-sets/{id}/values/{valueId}/retire` | anon | 401 | PASS | 2 |  |
| 101 | POST | `/api/v1/platform/master/option-sets/{id}/values/{valueId}/retire` | wrong-role:techA | 403 | PASS | 4 |  |
| 101 | POST | `/api/v1/platform/master/option-sets/{id}/values/{valueId}/retire` | malformed-empty:platform | 404 | PASS | 7 |  |
| 102 | GET | `/api/v1/platform/master/reasons` | anon | 401 | PASS | 5 |  |
| 102 | GET | `/api/v1/platform/master/reasons` | wrong-role:techA | 403 | PASS | 2 |  |
| 102 | GET | `/api/v1/platform/master/reasons` | happy:platform | 200 | PASS | 6 | array len=0 |
| 103 | POST | `/api/v1/platform/master/reasons` | anon | 401 | PASS | 5 |  |
| 103 | POST | `/api/v1/platform/master/reasons` | wrong-role:techA | 403 | PASS | 2 |  |
| 103 | POST | `/api/v1/platform/master/reasons` | malformed-empty:platform | 400 | PASS | 4 |  |
| 104 | GET | `/api/v1/platform/master/templates` | anon | 401 | PASS | 2 |  |
| 104 | GET | `/api/v1/platform/master/templates` | wrong-role:techA | 403 | PASS | 2 |  |
| 104 | GET | `/api/v1/platform/master/templates` | happy:platform | 200 | PASS | 7 | array len=2 |
| 105 | POST | `/api/v1/platform/master/templates` | anon | 401 | PASS | 2 |  |
| 105 | POST | `/api/v1/platform/master/templates` | wrong-role:techA | 403 | PASS | 3 |  |
| 105 | POST | `/api/v1/platform/master/templates` | malformed-empty:platform | 422 | PASS | 10 |  |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | anon | 401 | PASS | 8 |  |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | wrong-role:techA | 403 | PASS | 3 |  |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | unknown-id | 404 | PASS | 5 |  |
| 106 | GET | `/api/v1/platform/master/templates/{id}` | happy:platform | 404 | CHECK(404) | 6 | - |
| 107 | PUT | `/api/v1/platform/master/templates/{id}` | anon | 401 | PASS | 2 |  |
| 107 | PUT | `/api/v1/platform/master/templates/{id}` | wrong-role:techA | 403 | PASS | 2 |  |
| 107 | PUT | `/api/v1/platform/master/templates/{id}` | malformed-empty:platform | 404 | PASS | 8 |  |
| 108 | POST | `/api/v1/platform/master/templates/{id}/retire` | anon | 401 | PASS | 2 |  |
| 108 | POST | `/api/v1/platform/master/templates/{id}/retire` | wrong-role:techA | 403 | PASS | 26 |  |
| 108 | POST | `/api/v1/platform/master/templates/{id}/retire` | malformed-empty:platform | 404 | PASS | 9 |  |
| 109 | POST | `/api/v1/platform/master/templates/{id}/versions` | anon | 401 | PASS | 2 |  |
| 109 | POST | `/api/v1/platform/master/templates/{id}/versions` | wrong-role:techA | 403 | PASS | 2 |  |
| 109 | POST | `/api/v1/platform/master/templates/{id}/versions` | malformed-empty:platform | 404 | PASS | 22 |  |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | anon | 401 | PASS | 3 |  |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | wrong-role:techA | 403 | PASS | 3 |  |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | unknown-id | 404 | PASS | 6 |  |
| 110 | GET | `/api/v1/platform/master/templates/{id}/versions/{versionId}` | happy:platform | 404 | CHECK(404) | 6 | - |
| 111 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/approve` | anon | 401 | PASS | 5 |  |
| 111 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/approve` | wrong-role:techA | 403 | PASS | 2 |  |
| 111 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/approve` | malformed-empty:platform | 404 | PASS | 7 |  |
| 112 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/categories` | anon | 401 | PASS | 3 |  |
| 112 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/categories` | wrong-role:techA | 403 | PASS | 3 |  |
| 112 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/categories` | malformed-empty:platform | 404 | PASS | 26 |  |
| 113 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/items` | anon | 401 | PASS | 3 |  |
| 113 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/items` | wrong-role:techA | 403 | PASS | 3 |  |
| 113 | PUT | `/api/v1/platform/master/templates/{id}/versions/{versionId}/items` | malformed-empty:platform | 404 | PASS | 10 |  |
| 114 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/publish` | anon | 401 | PASS | 6 |  |
| 114 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/publish` | wrong-role:techA | 403 | PASS | 4 |  |
| 114 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/publish` | malformed-empty:platform | 404 | PASS | 9 |  |
| 115 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/reject` | anon | 401 | PASS | 4 |  |
| 115 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/reject` | wrong-role:techA | 403 | PASS | 3 |  |
| 115 | POST | `/api/v1/platform/master/templates/{id}/versions/{versionId}/reject` | malformed-empty:platform | 404 | PASS | 8 |  |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | anon | 401 | PASS | 6 |  |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | wrong-role:techA | 403 | PASS | 3 |  |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | unknown-id | 422 | CHECK-422 | 6 |  |
| 116 | GET | `/api/v1/platform/master/{entityType}/{id}/impact` | happy:platform | 404 | CHECK(404) | 7 | - |
| 117 | GET | `/api/v1/platform/overview` | anon | 401 | PASS | 2 |  |
| 117 | GET | `/api/v1/platform/overview` | wrong-role:techA | 403 | PASS | 2 |  |
| 117 | GET | `/api/v1/platform/overview` | happy:platform | 200 | PASS | 704 | object keys=10 schemaProps=10 missingInResp=0 |
| 118 | GET | `/api/v1/platform/releases` | anon | 401 | PASS | 4 |  |
| 118 | GET | `/api/v1/platform/releases` | wrong-role:techA | 403 | PASS | 2 |  |
| 118 | GET | `/api/v1/platform/releases` | happy:platform | 200 | PASS | 4 | array len=1 |
| 119 | POST | `/api/v1/platform/releases` | anon | 401 | PASS | 3 |  |
| 119 | POST | `/api/v1/platform/releases` | wrong-role:techA | 403 | PASS | 3 |  |
| 119 | POST | `/api/v1/platform/releases` | malformed-empty:platform | 422 | PASS | 7 |  |
| 120 | POST | `/api/v1/platform/releases/{id}/approve` | anon | 401 | PASS | 2 |  |
| 120 | POST | `/api/v1/platform/releases/{id}/approve` | wrong-role:techA | 403 | PASS | 2 |  |
| 120 | POST | `/api/v1/platform/releases/{id}/approve` | malformed-empty:platform | 404 | PASS | 9 |  |
| 121 | POST | `/api/v1/platform/releases/{id}/deprecate` | anon | 401 | PASS | 2 |  |
| 121 | POST | `/api/v1/platform/releases/{id}/deprecate` | wrong-role:techA | 403 | PASS | 2 |  |
| 121 | POST | `/api/v1/platform/releases/{id}/deprecate` | malformed-empty:platform | 404 | PASS | 7 |  |
| 122 | POST | `/api/v1/platform/releases/{id}/publish` | anon | 401 | PASS | 2 |  |
| 122 | POST | `/api/v1/platform/releases/{id}/publish` | wrong-role:techA | 403 | PASS | 3 |  |
| 122 | POST | `/api/v1/platform/releases/{id}/publish` | malformed-empty:platform | 404 | PASS | 8 |  |
| 123 | POST | `/api/v1/platform/releases/{id}/submit` | anon | 401 | PASS | 4 |  |
| 123 | POST | `/api/v1/platform/releases/{id}/submit` | wrong-role:techA | 403 | PASS | 3 |  |
| 123 | POST | `/api/v1/platform/releases/{id}/submit` | malformed-empty:platform | 404 | PASS | 7 |  |
| 124 | POST | `/api/v1/platform/seed/default-checklist` | anon | 401 | PASS | 2 |  |
| 124 | POST | `/api/v1/platform/seed/default-checklist` | wrong-role:techA | 403 | PASS | 2 |  |
| 124 | POST | `/api/v1/platform/seed/default-checklist` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 57 |  |
| 125 | POST | `/api/v1/platform/users` | anon | 401 | PASS | 4 |  |
| 125 | POST | `/api/v1/platform/users` | wrong-role:techA | 403 | PASS | 2 |  |
| 125 | POST | `/api/v1/platform/users` | malformed-empty:platform | 400 | PASS | 3 |  |
| 126 | POST | `/api/v1/platform/users/{userId}/disable` | anon | 401 | PASS | 2 |  |
| 126 | POST | `/api/v1/platform/users/{userId}/disable` | wrong-role:techA | 403 | PASS | 3 |  |
| 126 | POST | `/api/v1/platform/users/{userId}/disable` | malformed-empty:platform | 400 | PASS | 4 |  |
| 127 | POST | `/api/v1/platform/users/{userId}/password-reset` | anon | 401 | PASS | 2 |  |
| 127 | POST | `/api/v1/platform/users/{userId}/password-reset` | wrong-role:techA | 403 | PASS | 2 |  |
| 127 | POST | `/api/v1/platform/users/{userId}/password-reset` | malformed-empty:platform | 400 | PASS | 4 |  |
| 128 | POST | `/api/v1/platform/users/{userId}/reactivate` | anon | 401 | PASS | 3 |  |
| 128 | POST | `/api/v1/platform/users/{userId}/reactivate` | wrong-role:techA | 403 | PASS | 3 |  |
| 128 | POST | `/api/v1/platform/users/{userId}/reactivate` | malformed-empty:platform | 400 | PASS | 3 |  |
| 129 | POST | `/api/v1/platform/users/{userId}/transfer` | anon | 401 | PASS | 2 |  |
| 129 | POST | `/api/v1/platform/users/{userId}/transfer` | wrong-role:techA | 403 | PASS | 2 |  |
| 129 | POST | `/api/v1/platform/users/{userId}/transfer` | malformed-empty:platform | 400 | PASS | 4 |  |
| 130 | GET | `/api/v1/platform/workshops` | anon | 401 | PASS | 3 |  |
| 130 | GET | `/api/v1/platform/workshops` | wrong-role:techA | 403 | PASS | 3 |  |
| 130 | GET | `/api/v1/platform/workshops` | happy:platform | 200 | PASS | 15 | array len=5 |
| 131 | POST | `/api/v1/platform/workshops` | anon | 401 | PASS | 2 |  |
| 131 | POST | `/api/v1/platform/workshops` | wrong-role:techA | 403 | PASS | 2 |  |
| 131 | POST | `/api/v1/platform/workshops` | malformed-empty:platform | 400 | PASS | 7 |  |
| 132 | PUT | `/api/v1/platform/workshops/{id}` | anon | 401 | PASS | 2 |  |
| 132 | PUT | `/api/v1/platform/workshops/{id}` | wrong-role:techA | 403 | PASS | 2 |  |
| 132 | PUT | `/api/v1/platform/workshops/{id}` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 13 |  |
| 133 | POST | `/api/v1/platform/workshops/{id}/deactivate` | anon | 401 | PASS | 3 |  |
| 133 | POST | `/api/v1/platform/workshops/{id}/deactivate` | wrong-role:techA | 403 | PASS | 4 |  |
| 133 | POST | `/api/v1/platform/workshops/{id}/deactivate` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 21 |  |
| 134 | POST | `/api/v1/platform/workshops/{id}/reactivate` | anon | 401 | PASS | 2 |  |
| 134 | POST | `/api/v1/platform/workshops/{id}/reactivate` | wrong-role:techA | 403 | PASS | 2 |  |
| 134 | POST | `/api/v1/platform/workshops/{id}/reactivate` | malformed-empty:platform | 200 | CHECK-200-accepted-empty-body | 11 |  |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | anon | 401 | PASS | 4 |  |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | wrong-role:techA | 403 | PASS | 4 |  |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | unknown-id | 404 | PASS | 16 |  |
| 135 | GET | `/api/v1/platform/workshops/{workshopId}` | happy:platform | 200 | PASS | 9 | object keys=4 schemaProps=5 missingInResp=1 |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | anon | 401 | PASS | 4 |  |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | wrong-role:techA | 403 | PASS | 5 |  |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | unknown-id | 404 | PASS | 5 |  |
| 136 | GET | `/api/v1/platform/workshops/{workshopId}/hierarchy` | happy:platform | 200 | PASS | 10 | object keys=6 schemaProps=8 missingInResp=2 |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | anon | 401 | PASS | 4 |  |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | wrong-role:techA | 200 | FAIL-200-wrong-role | 27 |  |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | unknown-id | 404 | PASS | 8 |  |
| 137 | GET | `/api/v1/reference/dropdowns/{setCode}` | happy:platform | 200 | PASS | 12 | array len=20 |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | anon | 401 | PASS | 4 |  |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | wrong-role:techA | 200 | FAIL-200-wrong-role | 12 |  |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | unknown-id | 404 | PASS | 8 |  |
| 138 | GET | `/api/v1/reference/enums/{enumCode}` | happy:platform | 200 | PASS | 8 | array len=6 |
| 139 | POST | `/api/v1/reference/enums/{enumCode}` | anon | 401 | PASS | 5 |  |
| 139 | POST | `/api/v1/reference/enums/{enumCode}` | wrong-role:techA | 403 | PASS | 6 |  |
| 139 | POST | `/api/v1/reference/enums/{enumCode}` | malformed-empty:platform | 422 | PASS | 6 |  |
| 140 | PUT | `/api/v1/reference/enums/{enumCode}/reorder` | anon | 401 | PASS | 2 |  |
| 140 | PUT | `/api/v1/reference/enums/{enumCode}/reorder` | wrong-role:techA | 400 | PASS | 4 |  |
| 140 | PUT | `/api/v1/reference/enums/{enumCode}/reorder` | malformed-empty:platform | 400 | PASS | 4 |  |
| 141 | PUT | `/api/v1/reference/enums/{enumCode}/{code}` | anon | 401 | PASS | 4 |  |
| 141 | PUT | `/api/v1/reference/enums/{enumCode}/{code}` | wrong-role:techA | 403 | PASS | 4 |  |
| 141 | PUT | `/api/v1/reference/enums/{enumCode}/{code}` | malformed-empty:platform | 404 | PASS | 12 |  |
| 142 | POST | `/api/v1/reference/enums/{enumCode}/{code}/publish` | anon | 401 | PASS | 2 |  |
| 142 | POST | `/api/v1/reference/enums/{enumCode}/{code}/publish` | wrong-role:techA | 403 | PASS | 6 |  |
| 142 | POST | `/api/v1/reference/enums/{enumCode}/{code}/publish` | malformed-empty:platform | 404 | PASS | 8 |  |
| 143 | POST | `/api/v1/reference/enums/{enumCode}/{code}/retire` | anon | 401 | PASS | 2 |  |
| 143 | POST | `/api/v1/reference/enums/{enumCode}/{code}/retire` | wrong-role:techA | 403 | PASS | 3 |  |
| 143 | POST | `/api/v1/reference/enums/{enumCode}/{code}/retire` | malformed-empty:platform | 422 | PASS | 8 |  |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | anon | 401 | PASS | 2 |  |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | wrong-role:techA | 404 | PASS | 8 |  |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | unknown-id | 404 | PASS | 7 |  |
| 144 | GET | `/api/v1/reference/statuses/{statusType}` | happy:platform | 404 | CHECK(404) | 33 | - |
| 145 | POST | `/api/v1/reference/statuses/{statusType}` | anon | 401 | PASS | 2 |  |
| 145 | POST | `/api/v1/reference/statuses/{statusType}` | wrong-role:techA | 403 | PASS | 3 |  |
| 145 | POST | `/api/v1/reference/statuses/{statusType}` | malformed-empty:platform | 404 | PASS | 8 |  |
| 146 | PUT | `/api/v1/reference/statuses/{statusType}/reorder` | anon | 401 | PASS | 2 |  |
| 146 | PUT | `/api/v1/reference/statuses/{statusType}/reorder` | wrong-role:techA | 400 | PASS | 3 |  |
| 146 | PUT | `/api/v1/reference/statuses/{statusType}/reorder` | malformed-empty:platform | 400 | PASS | 3 |  |
| 147 | PUT | `/api/v1/reference/statuses/{statusType}/{code}` | anon | 401 | PASS | 3 |  |
| 147 | PUT | `/api/v1/reference/statuses/{statusType}/{code}` | wrong-role:techA | 403 | PASS | 5 |  |
| 147 | PUT | `/api/v1/reference/statuses/{statusType}/{code}` | malformed-empty:platform | 404 | PASS | 8 |  |
| 148 | POST | `/api/v1/reference/statuses/{statusType}/{code}/publish` | anon | 401 | PASS | 2 |  |
| 148 | POST | `/api/v1/reference/statuses/{statusType}/{code}/publish` | wrong-role:techA | 403 | PASS | 5 |  |
| 148 | POST | `/api/v1/reference/statuses/{statusType}/{code}/publish` | malformed-empty:platform | 404 | PASS | 7 |  |
| 149 | POST | `/api/v1/reference/statuses/{statusType}/{code}/retire` | anon | 401 | PASS | 2 |  |
| 149 | POST | `/api/v1/reference/statuses/{statusType}/{code}/retire` | wrong-role:techA | 403 | PASS | 6 |  |
| 149 | POST | `/api/v1/reference/statuses/{statusType}/{code}/retire` | malformed-empty:platform | 404 | PASS | 11 |  |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | anon | 401 | PASS | 4 |  |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | wrong-role:techA | 404 | PASS | 14 |  |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | unknown-id | 404 | PASS | 22 |  |
| 150 | GET | `/api/v1/reference/transitions/{entity}` | happy:platform | 404 | CHECK(404) | 8 | - |
| 151 | PUT | `/api/v1/reference/transitions/{entity}` | anon | 401 | PASS | 3 |  |
| 151 | PUT | `/api/v1/reference/transitions/{entity}` | wrong-role:techA | 400 | PASS | 5 |  |
| 151 | PUT | `/api/v1/reference/transitions/{entity}` | malformed-empty:platform | 400 | PASS | 4 |  |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | anon | 401 | PASS | 2 |  |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | wrong-role:techA | 404 | PASS | 6 |  |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | unknown-id | 404 | PASS | 6 |  |
| 152 | GET | `/api/v1/reference/{domain}/{key}/impact` | happy:platform | 404 | CHECK(404) | 5 | - |
| 153 | GET | `/api/v1/technician/jobs` | anon | 401 | PASS | 2 |  |
| 153 | GET | `/api/v1/technician/jobs` | wrong-role:workshopA | 403 | PASS | 4 |  |
| 153 | GET | `/api/v1/technician/jobs` | happy:techA | 200 | PASS | 54 | object keys=5 schemaProps=5 missingInResp=0 |
| 153 | GET | `/api/v1/technician/jobs` | bad-pagination | 400 | PASS | 8 |  |
| 154 | GET | `/api/v1/technician/jobs/{id}` | anon | 401 | PASS | 2 |  |
| 154 | GET | `/api/v1/technician/jobs/{id}` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 154 | GET | `/api/v1/technician/jobs/{id}` | unknown-id | 404 | PASS | 26 |  |
| 154 | GET | `/api/v1/technician/jobs/{id}` | happy:techA | 404 | CHECK(404) | 32 | - |
| 155 | POST | `/api/v1/technician/jobs/{id}/accept` | anon | 401 | PASS | 2 |  |
| 155 | POST | `/api/v1/technician/jobs/{id}/accept` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 155 | POST | `/api/v1/technician/jobs/{id}/accept` | malformed-empty:techA | 404 | PASS | 9 |  |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | anon | 401 | PASS | 4 |  |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | wrong-role:workshopA | 403 | PASS | 4 |  |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | unknown-id | 404 | PASS | 13 |  |
| 156 | GET | `/api/v1/technician/jobs/{id}/checklist` | happy:techA | 404 | CHECK(404) | 8 | - |
| 157 | POST | `/api/v1/technician/jobs/{id}/complete` | anon | 401 | PASS | 3 |  |
| 157 | POST | `/api/v1/technician/jobs/{id}/complete` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 157 | POST | `/api/v1/technician/jobs/{id}/complete` | malformed-empty:techA | 404 | PASS | 8 |  |
| 158 | POST | `/api/v1/technician/jobs/{id}/decline` | anon | 401 | PASS | 4 |  |
| 158 | POST | `/api/v1/technician/jobs/{id}/decline` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 158 | POST | `/api/v1/technician/jobs/{id}/decline` | malformed-empty:techA | 404 | PASS | 8 |  |
| 159 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}` | anon | 401 | PASS | 5 |  |
| 159 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}` | wrong-role:workshopA | 403 | PASS | 9 |  |
| 159 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}` | malformed-empty:techA | 404 | PASS | 9 |  |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | anon | 401 | PASS | 2 |  |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | unknown-id | 404 | PASS | 8 |  |
| 160 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence` | happy:techA | 404 | CHECK(404) | 9 | - |
| 161 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/init` | anon | 401 | PASS | 2 |  |
| 161 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/init` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 161 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/init` | malformed-empty:techA | 404 | PASS | 8 |  |
| 162 | DELETE | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}` | anon | 401 | PASS | 2 |  |
| 162 | DELETE | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 162 | DELETE | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}` | malformed-empty:techA | 404 | PASS | 7 |  |
| 163 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete` | anon | 401 | PASS | 7 |  |
| 163 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete` | wrong-role:workshopA | 403 | PASS | 11 |  |
| 163 | POST | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/complete` | malformed-empty:techA | 404 | PASS | 10 |  |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | anon | 401 | PASS | 3 |  |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | unknown-id | 404 | PASS | 9 |  |
| 164 | GET | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | happy:techA | 404 | CHECK(404) | 10 | - |
| 165 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | anon | 401 | PASS | 2 |  |
| 165 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 165 | PUT | `/api/v1/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}/content` | malformed-empty:techA | 415 | PASS | 3 |  |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | anon | 401 | PASS | 2 |  |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | wrong-role:workshopA | 403 | PASS | 7 |  |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | unknown-id | 404 | PASS | 7 |  |
| 166 | GET | `/api/v1/technician/jobs/{id}/review` | happy:techA | 404 | CHECK(404) | 11 | - |
| 167 | POST | `/api/v1/technician/jobs/{id}/signature` | anon | 401 | PASS | 28 |  |
| 167 | POST | `/api/v1/technician/jobs/{id}/signature` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 167 | POST | `/api/v1/technician/jobs/{id}/signature` | malformed-empty:techA | 404 | PASS | 10 |  |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | anon | 401 | PASS | 20 |  |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | unknown-id | 404 | PASS | 8 |  |
| 168 | GET | `/api/v1/technician/jobs/{id}/summary` | happy:techA | 404 | CHECK(404) | 13 | - |
| 169 | POST | `/api/v1/technician/jobs/{id}/sync` | anon | 401 | PASS | 2 |  |
| 169 | POST | `/api/v1/technician/jobs/{id}/sync` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 169 | POST | `/api/v1/technician/jobs/{id}/sync` | malformed-empty:techA | 404 | PASS | 9 |  |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | anon | 401 | PASS | 2 |  |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | unknown-id | 404 | PASS | 13 |  |
| 170 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts` | happy:techA | 404 | CHECK(404) | 10 | - |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | anon | 401 | PASS | 2 |  |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | wrong-role:workshopA | 403 | PASS | 4 |  |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | unknown-id | 404 | PASS | 11 |  |
| 171 | GET | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}` | happy:techA | 404 | CHECK(404) | 12 | - |
| 172 | POST | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` | anon | 401 | PASS | 3 |  |
| 172 | POST | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` | wrong-role:workshopA | 403 | PASS | 4 |  |
| 172 | POST | `/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve` | malformed-empty:techA | 404 | PASS | 10 |  |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | anon | 401 | PASS | 3 |  |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | unknown-id | 404 | PASS | 14 |  |
| 173 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | happy:techA | 404 | CHECK(404) | 9 | - |
| 174 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | anon | 401 | PASS | 4 |  |
| 174 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 174 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | malformed-empty:techA | 404 | PASS | 12 |  |
| 175 | DELETE | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | anon | 401 | PASS | 2 |  |
| 175 | DELETE | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 175 | DELETE | `/api/v1/technician/jobs/{jobId}/vehicle-photo` | malformed-empty:techA | 404 | PASS | 12 |  |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | anon | 401 | PASS | 4 |  |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | unknown-id | 404 | PASS | 11 |  |
| 176 | GET | `/api/v1/technician/jobs/{jobId}/vehicle-photo/content` | happy:techA | 404 | CHECK(404) | 12 | - |
| 177 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/complete` | anon | 401 | PASS | 2 |  |
| 177 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/complete` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 177 | POST | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/complete` | malformed-empty:techA | 404 | PASS | 14 |  |
| 178 | PUT | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/content` | anon | 401 | PASS | 2 |  |
| 178 | PUT | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/content` | wrong-role:workshopA | 403 | PASS | 2 |  |
| 178 | PUT | `/api/v1/technician/jobs/{jobId}/vehicle-photo/{photoId}/content` | malformed-empty:techA | 415 | PASS | 4 |  |
| 179 | GET | `/api/v1/technician/notifications` | anon | 401 | PASS | 4 |  |
| 179 | GET | `/api/v1/technician/notifications` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 179 | GET | `/api/v1/technician/notifications` | happy:techA | 200 | PASS | 13 | array len=50 |
| 180 | GET | `/api/v1/technician/notifications/paged` | anon | 401 | PASS | 4 |  |
| 180 | GET | `/api/v1/technician/notifications/paged` | wrong-role:workshopA | 403 | PASS | 3 |  |
| 180 | GET | `/api/v1/technician/notifications/paged` | happy:techA | 200 | PASS | 9 | object keys=6 schemaProps=6 missingInResp=0 |
| 180 | GET | `/api/v1/technician/notifications/paged` | bad-pagination | 200 | CHECK-200 | 19 |  |
| 181 | POST | `/api/v1/technician/notifications/{id}/read` | anon | 401 | PASS | 3 |  |
| 181 | POST | `/api/v1/technician/notifications/{id}/read` | wrong-role:workshopA | 403 | PASS | 5 |  |
| 181 | POST | `/api/v1/technician/notifications/{id}/read` | malformed-empty:techA | 404 | PASS | 11 |  |
| 182 | GET | `/api/v1/workshop/dashboard` | anon | 401 | PASS | 3 |  |
| 182 | GET | `/api/v1/workshop/dashboard` | wrong-role:platform | 403 | PASS | 5 |  |
| 182 | GET | `/api/v1/workshop/dashboard` | happy:workshopA | 200 | PASS | 57 | object keys=13 schemaProps=13 missingInResp=0 |
| 183 | GET | `/api/v1/workshop/delivery-channels` | anon | 401 | PASS | 2 |  |
| 183 | GET | `/api/v1/workshop/delivery-channels` | wrong-role:platform | 403 | PASS | 2 |  |
| 183 | GET | `/api/v1/workshop/delivery-channels` | happy:workshopA | 200 | PASS | 3 | object keys=1 schemaProps=1 missingInResp=0 |
| 184 | GET | `/api/v1/workshop/jobs` | anon | 401 | PASS | 4 |  |
| 184 | GET | `/api/v1/workshop/jobs` | wrong-role:platform | 403 | PASS | 7 |  |
| 184 | GET | `/api/v1/workshop/jobs` | happy:workshopA | 200 | PASS | 17 | object keys=5 schemaProps=5 missingInResp=0 |
| 184 | GET | `/api/v1/workshop/jobs` | bad-pagination | 400 | PASS | 11 |  |
| 185 | POST | `/api/v1/workshop/jobs` | anon | 401 | PASS | 2 |  |
| 185 | POST | `/api/v1/workshop/jobs` | wrong-role:platform | 403 | PASS | 2 |  |
| 185 | POST | `/api/v1/workshop/jobs` | malformed-empty:workshopA | 422 | PASS | 11 |  |
| 186 | GET | `/api/v1/workshop/jobs/counts` | anon | 401 | PASS | 4 |  |
| 186 | GET | `/api/v1/workshop/jobs/counts` | wrong-role:platform | 403 | PASS | 2 |  |
| 186 | GET | `/api/v1/workshop/jobs/counts` | happy:workshopA | 200 | PASS | 10 | object keys=11 schemaProps=11 missingInResp=0 |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | anon | 401 | PASS | 2 |  |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | wrong-role:platform | 403 | PASS | 2 |  |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | unknown-id | 404 | PASS | 9 |  |
| 187 | GET | `/api/v1/workshop/jobs/{id}` | happy:workshopA | 404 | CHECK(404) | 10 | - |
| 188 | PUT | `/api/v1/workshop/jobs/{id}` | anon | 401 | PASS | 2 |  |
| 188 | PUT | `/api/v1/workshop/jobs/{id}` | wrong-role:platform | 403 | PASS | 3 |  |
| 188 | PUT | `/api/v1/workshop/jobs/{id}` | malformed-empty:workshopA | 404 | PASS | 8 |  |
| 189 | PATCH | `/api/v1/workshop/jobs/{id}` | anon | 401 | PASS | 4 |  |
| 189 | PATCH | `/api/v1/workshop/jobs/{id}` | wrong-role:platform | 403 | PASS | 3 |  |
| 189 | PATCH | `/api/v1/workshop/jobs/{id}` | malformed-empty:workshopA | 404 | PASS | 11 |  |
| 190 | POST | `/api/v1/workshop/jobs/{id}/acknowledge` | anon | 401 | PASS | 4 |  |
| 190 | POST | `/api/v1/workshop/jobs/{id}/acknowledge` | wrong-role:platform | 403 | PASS | 3 |  |
| 190 | POST | `/api/v1/workshop/jobs/{id}/acknowledge` | malformed-empty:workshopA | 404 | PASS | 9 |  |
| 191 | POST | `/api/v1/workshop/jobs/{id}/approve` | anon | 401 | PASS | 2 |  |
| 191 | POST | `/api/v1/workshop/jobs/{id}/approve` | wrong-role:platform | 403 | PASS | 2 |  |
| 191 | POST | `/api/v1/workshop/jobs/{id}/approve` | malformed-empty:workshopA | 404 | PASS | 9 |  |
| 192 | POST | `/api/v1/workshop/jobs/{id}/assign` | anon | 401 | PASS | 2 |  |
| 192 | POST | `/api/v1/workshop/jobs/{id}/assign` | wrong-role:platform | 403 | PASS | 7 |  |
| 192 | POST | `/api/v1/workshop/jobs/{id}/assign` | malformed-empty:workshopA | 422 | PASS | 12 |  |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | anon | 401 | PASS | 2 |  |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | wrong-role:platform | 403 | PASS | 2 |  |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | unknown-id | 404 | PASS | 6 |  |
| 193 | GET | `/api/v1/workshop/jobs/{id}/assignments` | happy:workshopA | 404 | CHECK(404) | 24 | - |
| 194 | POST | `/api/v1/workshop/jobs/{id}/cancel` | anon | 401 | PASS | 2 |  |
| 194 | POST | `/api/v1/workshop/jobs/{id}/cancel` | wrong-role:platform | 403 | PASS | 2 |  |
| 194 | POST | `/api/v1/workshop/jobs/{id}/cancel` | malformed-empty:workshopA | 404 | PASS | 7 |  |
| 195 | POST | `/api/v1/workshop/jobs/{id}/close` | anon | 401 | PASS | 3 |  |
| 195 | POST | `/api/v1/workshop/jobs/{id}/close` | wrong-role:platform | 403 | PASS | 2 |  |
| 195 | POST | `/api/v1/workshop/jobs/{id}/close` | malformed-empty:workshopA | 404 | PASS | 7 |  |
| 196 | PUT | `/api/v1/workshop/jobs/{id}/consent` | anon | 401 | PASS | 2 |  |
| 196 | PUT | `/api/v1/workshop/jobs/{id}/consent` | wrong-role:platform | 403 | PASS | 17 |  |
| 196 | PUT | `/api/v1/workshop/jobs/{id}/consent` | malformed-empty:workshopA | 404 | PASS | 24 |  |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | anon | 401 | PASS | 2 |  |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | wrong-role:platform | 403 | PASS | 3 |  |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | unknown-id | 404 | PASS | 8 |  |
| 197 | GET | `/api/v1/workshop/jobs/{id}/documents` | happy:workshopA | 404 | CHECK(404) | 9 | - |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | anon | 401 | PASS | 2 |  |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | wrong-role:platform | 403 | PASS | 3 |  |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | unknown-id | 404 | PASS | 9 |  |
| 198 | GET | `/api/v1/workshop/jobs/{id}/documents/{documentId}/content` | happy:workshopA | 404 | CHECK(404) | 10 | - |
| 199 | POST | `/api/v1/workshop/jobs/{id}/documents/{type}/retry` | anon | 401 | PASS | 2 |  |
| 199 | POST | `/api/v1/workshop/jobs/{id}/documents/{type}/retry` | wrong-role:platform | 403 | PASS | 2 |  |
| 199 | POST | `/api/v1/workshop/jobs/{id}/documents/{type}/retry` | malformed-empty:workshopA | 404 | PASS | 23 |  |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | anon | 401 | PASS | 2 |  |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | wrong-role:platform | 403 | PASS | 3 |  |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | unknown-id | 404 | PASS | 11 |  |
| 200 | GET | `/api/v1/workshop/jobs/{id}/evidence/{evidenceId}/content` | happy:workshopA | 404 | CHECK(404) | 11 | - |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | anon | 401 | PASS | 2 |  |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | wrong-role:platform | 403 | PASS | 3 |  |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | unknown-id | 404 | PASS | 16 |  |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | happy:workshopA | 404 | CHECK(404) | 17 | - |
| 201 | GET | `/api/v1/workshop/jobs/{id}/history` | bad-pagination | 404 | CHECK-404 | 10 |  |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | anon | 401 | PASS | 2 |  |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | wrong-role:platform | 403 | PASS | 3 |  |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | unknown-id | 404 | PASS | 11 |  |
| 202 | GET | `/api/v1/workshop/jobs/{id}/public-link` | happy:workshopA | 404 | CHECK(404) | 11 | - |
| 203 | POST | `/api/v1/workshop/jobs/{id}/publish` | anon | 401 | PASS | 3 |  |
| 203 | POST | `/api/v1/workshop/jobs/{id}/publish` | wrong-role:platform | 403 | PASS | 4 |  |
| 203 | POST | `/api/v1/workshop/jobs/{id}/publish` | malformed-empty:workshopA | 404 | PASS | 10 |  |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | anon | 401 | PASS | 2 |  |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | wrong-role:platform | 403 | PASS | 2 |  |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | unknown-id | 404 | PASS | 10 |  |
| 204 | GET | `/api/v1/workshop/jobs/{id}/publish-checklist` | happy:workshopA | 404 | CHECK(404) | 10 | - |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | anon | 401 | PASS | 2 |  |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | wrong-role:platform | 403 | PASS | 3 |  |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | unknown-id | 404 | PASS | 11 |  |
| 205 | GET | `/api/v1/workshop/jobs/{id}/qr` | happy:workshopA | 404 | CHECK(404) | 11 | - |
| 206 | POST | `/api/v1/workshop/jobs/{id}/reject` | anon | 401 | PASS | 3 |  |
| 206 | POST | `/api/v1/workshop/jobs/{id}/reject` | wrong-role:platform | 403 | PASS | 3 |  |
| 206 | POST | `/api/v1/workshop/jobs/{id}/reject` | malformed-empty:workshopA | 404 | PASS | 30 |  |
| 207 | POST | `/api/v1/workshop/jobs/{id}/reopen` | anon | 401 | PASS | 2 |  |
| 207 | POST | `/api/v1/workshop/jobs/{id}/reopen` | wrong-role:platform | 403 | PASS | 3 |  |
| 207 | POST | `/api/v1/workshop/jobs/{id}/reopen` | malformed-empty:workshopA | 404 | PASS | 11 |  |
| 208 | POST | `/api/v1/workshop/jobs/{id}/reschedule` | anon | 401 | PASS | 2 |  |
| 208 | POST | `/api/v1/workshop/jobs/{id}/reschedule` | wrong-role:platform | 403 | PASS | 2 |  |
| 208 | POST | `/api/v1/workshop/jobs/{id}/reschedule` | malformed-empty:workshopA | 404 | PASS | 9 |  |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | anon | 401 | PASS | 2 |  |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | wrong-role:platform | 403 | PASS | 3 |  |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | unknown-id | 404 | PASS | 12 |  |
| 209 | GET | `/api/v1/workshop/jobs/{id}/review` | happy:workshopA | 404 | CHECK(404) | 11 | - |
| 210 | POST | `/api/v1/workshop/jobs/{id}/revoke` | anon | 401 | PASS | 3 |  |
| 210 | POST | `/api/v1/workshop/jobs/{id}/revoke` | wrong-role:platform | 403 | PASS | 3 |  |
| 210 | POST | `/api/v1/workshop/jobs/{id}/revoke` | malformed-empty:workshopA | 404 | PASS | 9 |  |
| 211 | POST | `/api/v1/workshop/jobs/{id}/rotate-token` | anon | 401 | PASS | 3 |  |
| 211 | POST | `/api/v1/workshop/jobs/{id}/rotate-token` | wrong-role:platform | 403 | PASS | 2 |  |
| 211 | POST | `/api/v1/workshop/jobs/{id}/rotate-token` | malformed-empty:workshopA | 404 | PASS | 12 |  |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | anon | 401 | PASS | 3 |  |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | wrong-role:platform | 403 | PASS | 4 |  |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | unknown-id | 404 | PASS | 10 |  |
| 212 | GET | `/api/v1/workshop/jobs/{id}/signature/content` | happy:workshopA | 404 | CHECK(404) | 10 | - |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | anon | 401 | PASS | 5 |  |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | wrong-role:platform | 403 | PASS | 3 |  |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | unknown-id | 404 | PASS | 12 |  |
| 213 | GET | `/api/v1/workshop/jobs/{id}/submissions` | happy:workshopA | 404 | CHECK(404) | 11 | - |
| 214 | POST | `/api/v1/workshop/jobs/{id}/unassign` | anon | 401 | PASS | 2 |  |
| 214 | POST | `/api/v1/workshop/jobs/{id}/unassign` | wrong-role:platform | 403 | PASS | 3 |  |
| 214 | POST | `/api/v1/workshop/jobs/{id}/unassign` | malformed-empty:workshopA | 404 | PASS | 9 |  |
| 215 | POST | `/api/v1/workshop/jobs/{id}/unpublish` | anon | 401 | PASS | 2 |  |
| 215 | POST | `/api/v1/workshop/jobs/{id}/unpublish` | wrong-role:platform | 403 | PASS | 3 |  |
| 215 | POST | `/api/v1/workshop/jobs/{id}/unpublish` | malformed-empty:workshopA | 404 | PASS | 11 |  |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | anon | 401 | PASS | 2 |  |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | wrong-role:platform | 403 | PASS | 4 |  |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | unknown-id | 404 | PASS | 11 |  |
| 216 | GET | `/api/v1/workshop/jobs/{jobId}/deliveries` | happy:workshopA | 200 | PASS | 11 | array len=0 |
| 217 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries` | anon | 401 | PASS | 2 |  |
| 217 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries` | wrong-role:platform | 403 | PASS | 2 |  |
| 217 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries` | malformed-empty:workshopA | 400 | PASS | 4 |  |
| 218 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries/{deliveryId}/retry` | anon | 401 | PASS | 2 |  |
| 218 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries/{deliveryId}/retry` | wrong-role:platform | 403 | PASS | 4 |  |
| 218 | POST | `/api/v1/workshop/jobs/{jobId}/deliveries/{deliveryId}/retry` | malformed-empty:workshopA | 400 | PASS | 4 |  |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | anon | 401 | PASS | 3 |  |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | wrong-role:platform | 403 | PASS | 3 |  |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | unknown-id | 404 | PASS | 14 |  |
| 219 | GET | `/api/v1/workshop/jobs/{jobId}/report` | happy:workshopA | 200 | PASS | 41 | object keys=15 schemaProps=17 missingInResp=2 |
| 220 | POST | `/api/v1/workshop/jobs/{jobId}/report/link` | anon | 401 | PASS | 4 |  |
| 220 | POST | `/api/v1/workshop/jobs/{jobId}/report/link` | wrong-role:platform | 403 | PASS | 5 |  |
| 220 | POST | `/api/v1/workshop/jobs/{jobId}/report/link` | malformed-empty:workshopA | 200 | CHECK-200-accepted-empty-body | 16 |  |
| 221 | POST | `/api/v1/workshop/jobs/{jobId}/report/link/revoke` | anon | 401 | PASS | 3 |  |
| 221 | POST | `/api/v1/workshop/jobs/{jobId}/report/link/revoke` | wrong-role:platform | 403 | PASS | 3 |  |
| 221 | POST | `/api/v1/workshop/jobs/{jobId}/report/link/revoke` | malformed-empty:workshopA | 400 | PASS | 10 |  |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | anon | 401 | PASS | 3 |  |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | wrong-role:platform | 403 | PASS | 3 |  |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | unknown-id | 404 | PASS | 9 |  |
| 222 | GET | `/api/v1/workshop/jobs/{jobId}/report/pdf` | happy:workshopA | 200 | PASS | 2729 | string |
| 223 | PUT | `/api/v1/workshop/jobs/{jobId}/report/pdf-download` | anon | 401 | PASS | 26 |  |
| 223 | PUT | `/api/v1/workshop/jobs/{jobId}/report/pdf-download` | wrong-role:platform | 403 | PASS | 2 |  |
| 223 | PUT | `/api/v1/workshop/jobs/{jobId}/report/pdf-download` | malformed-empty:workshopA | 400 | PASS | 3 |  |
| 224 | POST | `/api/v1/workshop/jobs/{jobId}/report/retry` | anon | 401 | PASS | 26 |  |
| 224 | POST | `/api/v1/workshop/jobs/{jobId}/report/retry` | wrong-role:platform | 403 | PASS | 16 |  |
| 224 | POST | `/api/v1/workshop/jobs/{jobId}/report/retry` | malformed-empty:workshopA | 200 | CHECK-200-accepted-empty-body | 14 |  |
| 225 | GET | `/api/v1/workshop/legacy/jobs` | anon | 401 | PASS | 2 |  |
| 225 | GET | `/api/v1/workshop/legacy/jobs` | wrong-role:platform | 403 | PASS | 4 |  |
| 225 | GET | `/api/v1/workshop/legacy/jobs` | happy:workshopA | 200 | PASS | 5 | array len=0 |
| 226 | GET | `/api/v1/workshop/legacy/jobs/counts` | anon | 401 | PASS | 20 |  |
| 226 | GET | `/api/v1/workshop/legacy/jobs/counts` | wrong-role:platform | 403 | PASS | 15 |  |
| 226 | GET | `/api/v1/workshop/legacy/jobs/counts` | happy:workshopA | 200 | PASS | 22 | object keys=10 schemaProps=10 missingInResp=0 |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | anon | 401 | PASS | 26 |  |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | wrong-role:platform | 403 | PASS | 16 |  |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | unknown-id | 404 | PASS | 22 |  |
| 227 | GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | happy:workshopA | 404 | CHECK(404) | 28 | - |
| 228 | GET | `/api/v1/workshop/master/categories` | anon | 401 | PASS | 26 |  |
| 228 | GET | `/api/v1/workshop/master/categories` | wrong-role:platform | 403 | PASS | 16 |  |
| 228 | GET | `/api/v1/workshop/master/categories` | happy:workshopA | 200 | PASS | 27 | array len=7 |
| 229 | GET | `/api/v1/workshop/master/items` | anon | 401 | PASS | 2 |  |
| 229 | GET | `/api/v1/workshop/master/items` | wrong-role:platform | 403 | PASS | 18 |  |
| 229 | GET | `/api/v1/workshop/master/items` | happy:workshopA | 200 | PASS | 87 | array len=31 |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | anon | 401 | PASS | 20 |  |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | wrong-role:platform | 403 | PASS | 16 |  |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | unknown-id | 404 | PASS | 18 |  |
| 230 | GET | `/api/v1/workshop/master/items/{versionId}` | happy:workshopA | 404 | CHECK(404) | 15 | - |
| 231 | GET | `/api/v1/workshop/notifications` | anon | 401 | PASS | 13 |  |
| 231 | GET | `/api/v1/workshop/notifications` | wrong-role:platform | 403 | PASS | 16 |  |
| 231 | GET | `/api/v1/workshop/notifications` | happy:workshopA | 200 | PASS | 21 | array len=13 |
| 232 | POST | `/api/v1/workshop/notifications/{id}/read` | anon | 401 | PASS | 26 |  |
| 232 | POST | `/api/v1/workshop/notifications/{id}/read` | wrong-role:platform | 403 | PASS | 16 |  |
| 232 | POST | `/api/v1/workshop/notifications/{id}/read` | malformed-empty:workshopA | 404 | PASS | 20 |  |
| 233 | GET | `/api/v1/workshop/staff` | anon | 401 | PASS | 11 |  |
| 233 | GET | `/api/v1/workshop/staff` | wrong-role:platform | 403 | PASS | 15 |  |
| 233 | GET | `/api/v1/workshop/staff` | happy:workshopA | 200 | PASS | 9 | array len=4 |
| 234 | POST | `/api/v1/workshop/technicians` | anon | 401 | PASS | 22 |  |
| 234 | POST | `/api/v1/workshop/technicians` | wrong-role:platform | 403 | PASS | 3 |  |
| 234 | POST | `/api/v1/workshop/technicians` | malformed-empty:workshopA | 400 | PASS | 13 |  |
| 235 | POST | `/api/v1/workshop/technicians/{userId}/disable` | anon | 401 | PASS | 1 |  |
| 235 | POST | `/api/v1/workshop/technicians/{userId}/disable` | wrong-role:platform | 403 | PASS | 2 |  |
| 235 | POST | `/api/v1/workshop/technicians/{userId}/disable` | malformed-empty:workshopA | 422 | PASS | 6 |  |
| 236 | POST | `/api/v1/workshop/technicians/{userId}/password-reset` | anon | 401 | PASS | 19 |  |
| 236 | POST | `/api/v1/workshop/technicians/{userId}/password-reset` | wrong-role:platform | 403 | PASS | 2 |  |
| 236 | POST | `/api/v1/workshop/technicians/{userId}/password-reset` | malformed-empty:workshopA | 400 | PASS | 15 |  |
| 237 | POST | `/api/v1/workshop/technicians/{userId}/reactivate` | anon | 401 | PASS | 15 |  |
| 237 | POST | `/api/v1/workshop/technicians/{userId}/reactivate` | wrong-role:platform | 403 | PASS | 16 |  |
| 237 | POST | `/api/v1/workshop/technicians/{userId}/reactivate` | malformed-empty:workshopA | 422 | PASS | 6 |  |
| 238 | GET | `/api/v1/workshop/template-versions/available` | anon | 401 | PASS | 2 |  |
| 238 | GET | `/api/v1/workshop/template-versions/available` | wrong-role:platform | 403 | PASS | 2 |  |
| 238 | GET | `/api/v1/workshop/template-versions/available` | happy:workshopA | 200 | PASS | 25 | array len=1 |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | anon | 401 | PASS | 24 |  |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | wrong-role:platform | 403 | PASS | 16 |  |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | unknown-id | 404 | PASS | 20 |  |
| 239 | GET | `/api/v1/workshop/template-versions/{versionId}` | happy:workshopA | 200 | PASS | 32 | object keys=7 schemaProps=7 missingInResp=0 |
| 240 | GET | `/api/v1/workshop/templates` | anon | 401 | PASS | 24 |  |
| 240 | GET | `/api/v1/workshop/templates` | wrong-role:platform | 403 | PASS | 2 |  |
| 240 | GET | `/api/v1/workshop/templates` | happy:workshopA | 200 | PASS | 21 | array len=3 |
| 241 | POST | `/api/v1/workshop/templates` | anon | 401 | PASS | 23 |  |
| 241 | POST | `/api/v1/workshop/templates` | wrong-role:platform | 403 | PASS | 16 |  |
| 241 | POST | `/api/v1/workshop/templates` | malformed-empty:workshopA | 400 | PASS | 16 |  |
| 242 | GET | `/api/v1/workshop/templates/versions` | anon | 401 | PASS | 2 |  |
| 242 | GET | `/api/v1/workshop/templates/versions` | wrong-role:platform | 403 | PASS | 13 |  |
| 242 | GET | `/api/v1/workshop/templates/versions` | happy:workshopA | 200 | PASS | 28 | array len=1 |
| 243 | GET | `/api/v1/workshop/templates/{id}` | anon | 401 | PASS | 19 |  |
| 243 | GET | `/api/v1/workshop/templates/{id}` | wrong-role:platform | 403 | PASS | 14 |  |
| 243 | GET | `/api/v1/workshop/templates/{id}` | unknown-id | 404 | PASS | 21 |  |
| 243 | GET | `/api/v1/workshop/templates/{id}` | happy:workshopA | 404 | CHECK(404) | 31 | - |
| 244 | POST | `/api/v1/workshop/templates/{id}/clone` | anon | 401 | PASS | 11 |  |
| 244 | POST | `/api/v1/workshop/templates/{id}/clone` | wrong-role:platform | 403 | PASS | 17 |  |
| 244 | POST | `/api/v1/workshop/templates/{id}/clone` | malformed-empty:workshopA | 404 | PASS | 21 |  |
| 245 | PUT | `/api/v1/workshop/templates/{id}/draft` | anon | 401 | PASS | 25 |  |
| 245 | PUT | `/api/v1/workshop/templates/{id}/draft` | wrong-role:platform | 403 | PASS | 16 |  |
| 245 | PUT | `/api/v1/workshop/templates/{id}/draft` | malformed-empty:workshopA | 400 | PASS | 17 |  |
| 246 | POST | `/api/v1/workshop/templates/{id}/draft` | anon | 401 | PASS | 15 |  |
| 246 | POST | `/api/v1/workshop/templates/{id}/draft` | wrong-role:platform | 403 | PASS | 15 |  |
| 246 | POST | `/api/v1/workshop/templates/{id}/draft` | malformed-empty:workshopA | 404 | PASS | 21 |  |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | anon | 401 | PASS | 25 |  |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | wrong-role:platform | 403 | PASS | 15 |  |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | unknown-id | 404 | PASS | 22 |  |
| 247 | GET | `/api/v1/workshop/templates/{id}/preview` | happy:workshopA | 404 | CHECK(404) | 31 | - |
| 248 | POST | `/api/v1/workshop/templates/{id}/publish` | anon | 401 | PASS | 1 |  |
| 248 | POST | `/api/v1/workshop/templates/{id}/publish` | wrong-role:platform | 403 | PASS | 24 |  |
| 248 | POST | `/api/v1/workshop/templates/{id}/publish` | malformed-empty:workshopA | 404 | PASS | 21 |  |
| 249 | POST | `/api/v1/workshop/templates/{id}/retire` | anon | 401 | PASS | 2 |  |
| 249 | POST | `/api/v1/workshop/templates/{id}/retire` | wrong-role:platform | 403 | PASS | 2 |  |
| 249 | POST | `/api/v1/workshop/templates/{id}/retire` | malformed-empty:workshopA | 404 | PASS | 25 |  |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | anon | 401 | PASS | 27 |  |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | wrong-role:platform | 403 | PASS | 15 |  |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | unknown-id | 404 | PASS | 21 |  |
| 250 | GET | `/api/v1/workshop/templates/{id}/versions` | happy:workshopA | 404 | CHECK(404) | 7 | - |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | anon | 401 | PASS | 2 |  |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | wrong-role:platform | 403 | PASS | 19 |  |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | unknown-id | 404 | PASS | 19 |  |
| 251 | GET | `/api/v1/workshop/templates/{id}/versions/{versionId}` | happy:workshopA | 404 | CHECK(404) | 32 | - |
| 252 | GET | `/api/v1/workshops/{workshopId}` | anon | 401 | PASS | 2 |  |
| 252 | GET | `/api/v1/workshops/{workshopId}` | wrong-role:platform | 200 | FAIL-200-wrong-role | 6 |  |
| 252 | GET | `/api/v1/workshops/{workshopId}` | unknown-id | 404 | PASS | 8 |  |
| 252 | GET | `/api/v1/workshops/{workshopId}` | happy:workshopA | 200 | PASS | 7 | object keys=4 schemaProps=5 missingInResp=1 |
