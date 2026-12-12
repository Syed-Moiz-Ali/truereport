# EXECUTION — AUDIT.2 case register

Wave B mutating cases (DB-asserted) + Wave D follow-ups. AUDIT.1 Q2 cases (817) are in ../API-RESULTS.md and evidence/Q2/cases.jsonl (not duplicated here). Part-1 DB before/after was snapshot-frozen (pymysql repeatable-read); DB state post-hoc verified in evidence/audit2/B-db-verify-part1.json and noted per row.

Total Wave B/D cases recorded: 92 · Verdicts: {'PASS': 70, 'FAIL-still-open-A-FF-05': 1, 'FAIL': 13, 'BLOCKED-BY-DESIGN': 1, 'BLOCKED-D-FF-02': 1, 'FAIL-still-open-D-FF-09': 1, '?': 3, 'FAIL-still-open-D-FF-10': 1, 'INFO': 1}

| ID | Surface | Case | Expected | Actual (status) | Verdict | Evidence |
|---|---|---|---|---|---|---|
| B-AUTH-01 | auth | login happy (platform) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/auth/login) |
| B-WS-01 | workshops | create A2-Workshop | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/workshops) |
| B-WS-02 | workshops | create A2 admin user (idempotency key) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/users) |
| B-WS-03 | workshops | edit A2 workshop name | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/workshops/01a26c0a-5222-7a0c-978f-16b5f66e146d) |
| B-WS-04 | workshops | deactivate with reason (A-FF-05 re-verify: empty body first on A2) | 2xx + DB change (see case file) | 200 | FAIL-still-open-A-FF-05  | B-cases jsonl (POST /api/v1/platform/workshops/01a26c0a-5222-7a0c-978f-16b5f66e146d/deactivate) |
| B-WS-05 | workshops | reactivate A2 workshop | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/workshops/01a26c0a-5222-7a0c-978f-16b5f66e146d/reactivate) |
| B-WS-06 | workshops/tenant | workshopB direct A2 workshop hierarchy (platform-only endpoint) | 2xx + DB change (see case file) | 403 | PASS  | B-cases jsonl (GET /api/v1/platform/workshops/01a26c0a-5222-7a0c-978f-16b5f66e146d/hierarchy) |
| B-ST-01 | staff | create A2 technician (idempotency) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians) |
| B-ST-02 | staff/idempotency | replay same Idempotency-Key -> one row | 2xx + DB change (see case file) | 200 | FAIL  | B-cases jsonl (POST /api/v1/workshop/technicians) |
| B-ST-03 | staff | reset A2 tech password | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians/01a26c0a-54ad-7e32-a647-6134b3db33dd/password-reset) |
| B-ST-04 | staff | login with reset password | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/auth/login) |
| B-ST-05 | staff | reset password back | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians/01a26c0a-54ad-7e32-a647-6134b3db33dd/password-reset) |
| B-ST-06 | staff | disable A2 tech with reason | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians/01a26c0a-54ad-7e32-a647-6134b3db33dd/disable) |
| B-ST-07 | staff | reactivate A2 tech | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians/01a26c0a-54ad-7e32-a647-6134b3db33dd/reactivate) |
| B-ST-08 | staff/transfer | transfer A2 tech A->B (platform) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/users/01a26c0a-54ad-7e32-a647-6134b3db33dd/transfer) |
| B-ST-09 | staff/transfer | transfer A2 tech B->A back | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/users/01a26c0a-54ad-7e32-a647-6134b3db33dd/transfer) |
| B-CAT-01 | categories | create A2-CAT | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/master/categories) |
| B-CAT-02 | categories | rename A2-CAT (en in translations) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/categories/01a26c0a-570d-7427-8a41-805f2b16c3af) |
| B-CAT-03 | categories | reorder A2-CAT to front | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/categories/reorder) |
| B-CAT-04 | categories | reorder restore | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/categories/reorder) |
| B-OPT-01 | option-sets | create A2-SET (expect 422 backend-defined) | 2xx + DB change (see case file) | 422 | BLOCKED-BY-DESIGN  | B-cases jsonl (POST /api/v1/platform/master/option-sets) |
| B-OPT-02 | option-sets | add A2-VAL to ISSUE_TYPE | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/master/option-sets/01a2310d-dbf8-7aca-a387-f1066f88d10e/values) |
| B-OPT-03 | option-sets | edit A2-VAL label | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/option-sets/01a2310d-dbf8-7aca-a387-f1066f88d10e/values/01a26c0a-595f-7cef-ae62-aa9408866508) |
| B-OPT-04 | option-sets | retire A2-VAL (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/option-sets/01a2310d-dbf8-7aca-a387-f1066f88d10e/values/01a26c0a-595f-7cef-ae62-aa9408866508/retire) |
| B-ITM-01 | items | create A2-ITEM-01 draft | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/master/items) |
| B-ITM-02 | items | put issue fields | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/items/01a26c0a-5a1a-7aae-8345-c177cfabbe81/versions/01a26c0a-5a1a-7440-93fe-fdacc1b36908/issue-fields) |
| B-ITM-03 | items | put measurement bands | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/items/01a26c0a-5a1a-7aae-8345-c177cfabbe81/versions/01a26c0a-5a1a-7440-93fe-fdacc1b36908/measurement-bands) |
| B-ITM-04 | items | put evidence rules (defect 2 photos) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/items/01a26c0a-5a1a-7aae-8345-c177cfabbe81/versions/01a26c0a-5a1a-7440-93fe-fdacc1b36908/evidence-rules) |
| B-ITM-05 | items/publish | translation-gate loop published on attempt 6 | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/items/{id}/versions/{versionId}/publish) |
| B-ITM-06 | items/publish | DB: item version PUBLISHED + reviewed translations exist | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/items/{id}/versions/{versionId}/publish) |
| B-TPL-01 | templates | create A2-TPL | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/master/templates) |
| B-TPL-02 | templates | put categories | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/categories) |
| B-TPL-03 | templates | put items (platform shape) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/items) |
| B-TPL-04 | templates | publish request (maker) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/publish) |
| B-TPL-05 | templates | self-approve (expect 409 BLOCKED D-FF-02) | 2xx + DB change (see case file) | 409 | BLOCKED-D-FF-02  | B-cases jsonl (POST /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/approve) |
| B-TPL-06 | templates | reject by proposer | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/reject) |
| B-TPL-07 | templates | re-request publish | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/master/templates/01a26c0b-ec11-71e5-9485-e3102f6e4659/versions/01a26c0b-ec13-747f-89f4-186d571c1025/publish) |
| B-WTPL-01 | workshop-templates | create A2-WorkshopTemplate | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/workshop/templates) |
| B-WTPL-02 | workshop-templates | save draft with A2 item | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/workshop/templates/01a26c0b-ed8e-7c23-94cb-23edba973c67/draft) |
| B-WTPL-03 | workshop-templates | publish workshop template | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/templates/01a26c0b-ed8e-7c23-94cb-23edba973c67/publish) |
| B-WTPL-04 | workshop-templates | clone A2 workshop template | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/workshop/templates/01a26c0b-ed8e-7c23-94cb-23edba973c67/clone) |
| B-WTPL-05 | workshop-templates | retire clone (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/templates/01a26c0b-eddb-7e9d-8943-38c0e81c6816/retire) |
| B-DOC-01 | documents | create without code (expect 422 re-verify) | 2xx + DB change (see case file) | 422 | FAIL-still-open-D-FF-09  | B-cases jsonl (POST /api/v1/platform/document-types) |
| B-DOC-02 | documents | create A2-DOC with explicit code | 2xx + DB change (see case file) | 201 | PASS  | B-cases jsonl (POST /api/v1/platform/document-types) |
| B-DOC-03 | documents | update A2-DOC (code kept) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/document-types/01a26c0b-ee2b-741a-a07d-0c9ae7e4ab35) |
| B-DOC-04 | documents | reorder A2-DOC front+restore | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/document-types/reorder) |
| B-DOC-05 | documents | reorder restore | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/document-types/reorder) |
| B-LANG-01 | languages | add he full payload | 2xx + DB change (see case file) | 200 | FAIL  | B-cases jsonl (POST /api/v1/platform/i18n/languages) |
| B-TR-01 | translations | edit A2 item label es (authored write) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/platform/i18n/content/ITEM/01a26c0a-5a1a-7440-93fe-fdacc1b36908/label?lang=es) |
| B-TR-02 | translations | reject a pending fr ITEM row (seeded safety-critical) | 2xx + DB change (see case file) | 200 | ?  | B-cases jsonl (GET /api/v1/platform/i18n/content/review?lang=fr&entityType=ITEM&size=3&page=0) |
| B-TR-03 | translations | reject pending fr row | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/i18n/content/ITEM/01a269ee-6fae-7f89-885f-e512d2c4743d/standardSpec/review?lang=fr) |
| B-TR-04 | translations | bulk dry-run de ITEM | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/i18n/content/review/bulk-approve) |
| B-TR-05 | translations | backfill dry-run ITEM es/fr/ar | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/i18n/content/backfill) |
| B-CLEAN-CAT2 | categories | retire A2-CAT after item retire (D-FF-10 re-verify) | 2xx + DB change (see case file) | 409 | FAIL-still-open-D-FF-10  | B-cases jsonl (POST /api/v1/platform/master/categories/01a26c0a-570d-7427-8a41-805f2b16c3af/retire) |
| B-CLEAN-LANG2 | languages | retire he (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (DELETE /api/v1/platform/i18n/languages/he) |
| B-CLEAN-WTPL2 | workshop-templates | retire A2 workshop template (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/templates/01a26c0b-ed8e-7c23-94cb-23edba973c67/retire) |
| B-CLEAN-STAFF2 | staff | disable A2 tech (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/technicians/01a26c0a-54ad-7e32-a647-6134b3db33dd/disable) |
| B-CLEAN-WS2 | workshops | deactivate A2 workshop (cleanup) | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/platform/workshops/01a26c0a-5222-7a0c-978f-16b5f66e146d/deactivate) |
| B-CONF-01 | sync/conflict | list conflicts | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts) |
| B-CONF-02 | sync/conflict | conflict detail | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01) |
| B-CONF-03 | sync/conflict | resolve attempt {'action': 'KEEP_SERVER'} | 2xx + DB change (see case file) | 400 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-03 | sync/conflict | resolve attempt {'action': 'SERVER'} | 2xx + DB change (see case file) | 400 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-03 | sync/conflict | resolve attempt {'strategy': 'SERVER'} | 2xx + DB change (see case file) | 400 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-03 | sync/conflict | resolve attempt {'resolution': 'KEEP_SERVER'} | 2xx + DB change (see case file) | 400 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-03 | sync/conflict | resolve attempt {'choice': 'SERVER'} | 2xx + DB change (see case file) | 400 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-04 | sign-off | summary after resolve | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/summary) |
| B-CONF-05 | sign-off | complete after resolve | 2xx + DB change (see case file) | 422 | FAIL  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/complete) |
| B-CONF-06 | sync/conflict | resolve USE_SERVER | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts/A2-ITEM-01/resolve) |
| B-CONF-07 | sync/conflict | conflicts after resolve | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/sync/conflicts) |
| B-CONF-08 | sign-off | summary after resolve (blockers cleared?) | 2xx + DB change (see case file) | 200 | ?  | B-cases jsonl (GET /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/summary) |
| B-CONF-11 | sign-off | complete after conflict resolution | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/complete) |
| B-JOBA-APPROVE4 | reports | approve | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/approve) |
| B-JOBA-ACK4 | reports | acknowledge | 2xx + DB change (see case file) | 422 | FAIL  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/acknowledge) |
| B-JOBA-LINK4 | reports/public-links | activate link | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/report/link) |
| B-JOBA-PDFTOGGLE4 | reports | pdf toggle off | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/report/pdf-download) |
| B-JOBA-PDFTOGGLE24 | reports | pdf toggle on | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/report/pdf-download) |
| B-JOBA-PUBLISH4 | reports/public-links | publish | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/publish) |
| B-JOBA-PUBLIC4 | public-links | public page no-auth | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /r/<token>) |
| B-DEL-04 | delivery | send EMAIL delivery | 2xx + DB change (see case file) | 400 | INFO  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/deliveries) |
| B-JOBA-RETRY4 | reports | report retry | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/report/retry) |
| B-JOBA-PDF4 | reports | workshop PDF bytes | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (GET /workshop/jobs/{id}/report/pdf) |
| B-JOBA-ROTATE4 | reports/public-links | rotate | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/rotate-token) |
| B-JOBA-REVOKE4 | reports/public-links | revoke CUSTOMER_REQUEST | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/report/link/revoke) |
| D-ACK-01 | resilience/ack | acknowledge with reason | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/acknowledge) |
| D-DEL-01 | delivery | send EMAIL delivery with Idempotency-Key | 2xx + DB change (see case file) | 422 | FAIL  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/deliveries) |
| D-DEL-02 | delivery/idempotency | replay same Idempotency-Key | 2xx + DB change (see case file) | 422 | FAIL  | B-cases jsonl (POST /workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/deliveries) |
| D-CONC-01 | concurrency | session1 accept | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (POST /api/v1/technician/jobs/01a26c0f-df25-77a3-a42a-70550b768a82/accept) |
| D-CONC-02 | concurrency | session1 save ENG-OIL baseVersion=0 | 2xx + DB change (see case file) | 200 | PASS  | B-cases jsonl (PUT /api/v1/technician/jobs/01a26c0f-df25-77a3-a42a-70550b768a82/items/ENG-OIL-01) |
| D-CONC-03 | concurrency | session2 save same item baseVersion=0 (expect 409) | 2xx + DB change (see case file) | 200 | FAIL  | B-cases jsonl (PUT /api/v1/technician/jobs/01a26c0f-df25-77a3-a42a-70550b768a82/items/ENG-OIL-01) |
| D-DBL-01 | resilience/double-submit | create job twice same Idempotency-Key | 2xx + DB change (see case file) | 201/201 | PASS  | B-cases jsonl (POST /workshop/jobs) |
| D-DEL-00 | delivery | republish jobA for delivery attempt | 2xx + DB change (see case file) | 200 | ?  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/publish) |
| D-DEL-05 | delivery | send EMAIL with language fields + Idempotency-Key | 2xx + DB change (see case file) | 403 | FAIL  | B-cases jsonl (POST /api/v1/workshop/jobs/01a26c0c-10e2-754d-9eff-234451718fd6/deliveries) |
