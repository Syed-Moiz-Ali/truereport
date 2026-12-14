# FULLTEST — S9 clean install, S10 load, S11 resilience

Measured 2026-12-14 on the local Windows dev machine against the packaged
server jar (`mvn -DskipTests package`), fresh databases created per probe and
dropped afterwards. Raw evidence: `evidence/fulltest/s9-clean-install.json`,
`s10-load.json`, `s11-resilience.json`. Scripts: `tools/qa/s9_clean_install.py`,
`tools/qa/load_probe.py`, `tools/qa/s11_resilience.py` (secrets read from the
gitignored `server/.env.local`, never printed).

## S9 — clean install

Fresh empty database → boot → Flyway migrates everything → dev seeders run →
health UP → seeded platform login 200; then **reboot on the same schema** →
healthy again with login 200. Both boots passed:

| Boot | Health | `platform@truereport.test` login |
|---|---|---|
| first (migrate + seed) | UP | 200 |
| second (restart) | UP | 200 |

This mirrors the CI boot-twice job locally. The install needs
`log_bin_trust_function_creators=1` for the trigger migrations on a
binlogging MySQL (the CI service grants SUPER instead).

## S10 — load: 5 endpoints, 50 VU × 60 s, bar p95 < 500 ms and 0 errors

| Endpoint | Requests OK | Errors | p50 | p95 | p99 | Verdict |
|---|---|---|---|---|---|---|
| `GET /actuator/health` | 68 047 | 0 | 38.6 ms | 77.9 ms | 90.0 ms | PASS |
| `GET /api/v1/i18n/languages` | 192 245 | 0 | 13.4 ms | 35.1 ms | 49.2 ms | PASS |
| `GET /api/v1/i18n/ui-messages/technician/manifest` | 51 174 | 0 | 58.5 ms | 108.1 ms | 132.0 ms | PASS |
| `GET /api/v1/platform/overview` | 9 254 | 0 | 324.2 ms | **357.6 ms** | 574.1 ms | PASS (after fixes) |
| `GET /api/v1/workshop/jobs?page=0&size=20` | 12 940 | 0 | 227.8 ms | 392.4 ms | 493.1 ms | PASS |

**Verdict: PASS** — every endpoint p95 < 500 ms with 0 errors.

### Defects found and fixed by this probe (both pinned by tests)

1. `PlatformOverviewService.recentActivity()` SELECTed the entire
   `platform_audit_events` table ordered by `occurred_at` and truncated to 8
   rows in Java — a full scan+sort on every `/platform/overview` request.
   Now `LIMIT 8` in SQL (`6781f3ad`, pinned by `PlatformOverviewServiceTest`).
2. `TranslationBacklogService.requiredItems()` ran one overlay `find()` per
   translation item (thousands of point queries per readiness/coverage call,
   which `/platform/overview` triggers through `localization.coverage()`).
   Now one batched `overlaysForLanguage` load per language (`d76d853b`,
   covered by the backlog branch/suite tests).

Before the fixes: overview p95 **4.2 s** at 50 VU (a genuine breach);
after: **358 ms**. Solo latency dropped 400 ms → ~50 ms.

Honest caveats: the first probe run reported tens of thousands of client-side
OSErrors on three endpoints; that was ephemeral-port exhaustion from
opening a socket per request, not a server error (the probe now uses one
keep-alive connection per VU, like k6). `platform-overview` p99 (574 ms)
exceeds 500 ms even though p95 passes.

## S11 — resilience

| Probe | Result |
|---|---|
| Provider down (LibreTranslate pointed at a dead port) | A real `FROM_CANONICAL` job was retried with backoff: attempts 0 → 1 → 2 → **FAILED(3)**, error recorded; the job never stayed RUNNING and the app never crashed. |
| Health during provider outage | liveness **UP** throughout; aggregate `/actuator/health` **DOWN (503)** — the provider indicator correctly reports degradation while the process keeps serving |
| Restart survival | Kill + reboot on the same database: liveness UP, seeded login 200, the job row persisted (`FAILED`, attempts 3) |

The aggregate-health degradation under a dead provider is recorded as the
observed (and reasonable) behaviour: liveness/readiness probes stay UP, so
orchestrators will not kill a serving pod over a translation outage.
