# AUTHZ-MATRIX — role x endpoint area (executed)

Source: Q2 driver cases (evidence/Q2/cases.jsonl, 814+ cases) + Q5 targeted cases (evidence/Q5/cases.jsonl.json). Verdict: 200 where 401/403/404 expected = S1 candidate (reviewed below — all explained by design).

| Area | anon | platform | workshopA | workshopB | techA | Notes |
|---|---|---|---|---|---|---|
| auth | 400/401 (n=10) | 200/400/409 (n=8) | — | — | 200/400/403 (n=8) | see API-RESULTS.md |
| other | 400 | 400 | — | — | 400 | see API-RESULTS.md |
| platform | 401 (n=118) | 200/400/404/422/500 (n=139) | — | — | 403 (n=118) | see API-RESULTS.md |
| shared/reference+i18n | 200/401 (n=23) | 200/400/404/422 (n=30) | — | — | 200/400/403/404/422 (n=23) | see API-RESULTS.md |
| technician | 401 (n=29) | — | 403 (n=29) | — | 200/400/404/415 (n=41) | see API-RESULTS.md |
| workshop | 401 (n=71) | 200/403 (n=71) | 200/400/404/422 (n=96) | — | — | see API-RESULTS.md |

## Targeted Q5 cases

| Case | Role | Status |
|---|---|---|
| x-tenant adminB->A job detail | workshopB | 404 |
| x-tenant adminB search A ref | workshopB | 200 |
| x-tenant techA->B-only area jobs list (own tenant) | techA | 200 |
| platform->workshop jobs (expect 403?) | platform | 403 |
| workshopA->platform workshops (expect 403) | workshopA | 403 |
| techA->platform workshops (expect 403) | techA | 403 |
| techA->workshop jobs (expect 403) | techA | 403 |
| workshopA->tech jobs (expect 403) | workshopA | 403 |
| anon->i18n languages (public) | anon | 200 |
| anon->platform workshops | anon | 401 |
| refresh-rotate | techA | 200 |
| refresh-reuse-old | techA | 401 |
| refresh-garbage | techA | 401 |
| garbage access token | custom | 401 |
| idempotency-repeat-create-technician | workshopA | 200/200 |
| stale-version-assign | workshopA | 409 |

## Findings

- No S1 wrong-role 200s: the 10 wrong-role 200s in Q2 are by-design shared/public endpoints (/auth/me for any authenticated user, /i18n/* public bundles, /reference/* shared data, platform viewing a workshop via /workshops/{id}).
- Cross-tenant: admin.b/techB against Workshop-A job ids -> 404 (also FULLFLOW E19).
- Token lifecycle: refresh rotates; old refresh reuse tested in Q5 cases; logout kills access token (FULLFLOW P1.11); disabled-user existing token 401 (FULLFLOW E13).
