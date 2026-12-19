# Observability: metrics, dashboards and alerting (M6-07)

Prometheus + Grafana + Alertmanager for the TrueReport API, provisioned as
code from `deploy/observability/`. Nothing here changes the application: the
API already exposes Micrometer metrics at `/actuator/prometheus`; this stack
scrapes, visualises and alerts on them.

Related runbooks: [`README.md`](README.md) (deploy stack),
[`BACKUP-RESTORE.md`](BACKUP-RESTORE.md) (the backup marker used by the
freshness alert), [`REVERSE-PROXY.md`](REVERSE-PROXY.md) (edge, which keeps
the actuator private).

## 1. What ships

| Path | Purpose |
|---|---|
| `deploy/observability/prometheus/prometheus.yml` | Scrape config: API at `api:8080`, bearer token from a secret file, self-scrape |
| `deploy/observability/prometheus/alerts.yml` | 16 alert rules (API, DB pool, storage, backups, auth, delivery, webhooks, billing, reports, signup captcha) |
| `deploy/observability/alertmanager/alertmanager.yml` | Routing, grouping, placeholder webhook receiver, inhibition |
| `deploy/observability/grafana/provisioning/` | Datasource (`uid: prometheus`) and dashboard provider |
| `deploy/observability/grafana/dashboards/` | `api-overview.json` and `business.json` |
| `deploy/observability/backup-freshness-textfile.sh` | Turns the M6-02 `.last-success` marker into a Prometheus gauge |
| `tools/gate_observability.js` | Anti-rot gate (see §8) |
| `docker-compose.yml` services | `prometheus`, `alertmanager`, `grafana` behind the `observability` profile |

## 2. Bring-up

1. Fill `deploy/.env` (copy from `.env.example`) with the observability names:
   `OBS_BIND` (loopback default), `PROMETHEUS_PORT`, `ALERTMANAGER_PORT`,
   `GRAFANA_PORT`, `GRAFANA_ADMIN_USER`, `GRAFANA_ADMIN_PASSWORD`,
   `OBS_SECRETS_DIR`.
2. Create the secret **files** (values never in the repo; the directory is
   gitignored):
   ```bash
   mkdir -p deploy/observability/secrets
   # Prometheus scrape bearer token - see §3
   printf '%s' "$PROMETHEUS_SCRAPE_TOKEN" > deploy/observability/secrets/api-token
   # Alertmanager receiver URL - from ALERT_WEBHOOK_URL
   printf '%s' "$ALERT_WEBHOOK_URL" > deploy/observability/secrets/webhook-url
   chmod 600 deploy/observability/secrets/*
   ```
3. Start the profile next to the API:
   ```bash
   cd deploy
   docker compose --profile observability up -d
   ```
4. Reach the UIs over an SSH tunnel (all three bind `OBS_BIND`, loopback by
   default): Prometheus `:9090`, Alertmanager `:9093`, Grafana `:3000`.

Prometheus keeps 30 days of TSDB data in the `prometheus-data` volume.

## 3. Scrape authentication (PLATFORM_ADMIN / PLATFORM_OWNER)

The endpoint is private twice over:

- **Edge:** `deploy/proxy/Caddyfile` answers 404 for `/actuator/*` except
  `/actuator/health`, so Prometheus must live on the internal compose network
  and scrape `api:8080`.
- **Application:** `SecurityConfig` enforces
  `hasAnyRole("PLATFORM_ADMIN", "PLATFORM_OWNER")` on `/actuator/prometheus`
  inside that network. Network location alone does not authenticate a request.

`prometheus.yml` therefore sends a bearer token read from
`/etc/prometheus/secrets/api-token` (`authorization.credentials_file`).
Prometheus re-reads the file on every scrape, so rotation is replacing the
file - no restart.

**M6-08 follow-up (resolved).** M6-07 documented that, after the M2-01
matcher split, only a legacy `PLATFORM_ADMIN` token could scrape. The
matcher is now widened to `PLATFORM_ADMIN` **or** `PLATFORM_OWNER`
(`ActuatorPrometheusSecurityTest` pins the matrix):

- `PLATFORM_OWNER` (what a normal platform login emits) → **200**
- legacy `PLATFORM_ADMIN` → **200** (the M2-01 grace mapping)
- `PLATFORM_BILLING`, `PLATFORM_SUPPORT_RO` → **403** (deliberately not
  widened: metrics are an operational surface, not a billing/support one)
- workshop admin / technician → **403**; unauthenticated → **401**

Access tokens are still short lived (`JWT_ACCESS_TTL`, 15m in prod), so the
scrape token file must be refreshed by a small ops cron (login as the platform
service account, write the file atomically before expiry) until a dedicated
long-lived scrape credential exists. Until a valid token exists the scrape
returns 401/403, `up` is 0 and `TrueReportApiDown` fires - a silent no-data
dashboard is worse than a loud alert.

## 4. Metric inventory

Only these names exist. Every custom meter is registered in
`server/src/main/java`; the gate derives this list from the source, so the
table and the code cannot drift.

| Code name | Prometheus series | Type | Tags (values from code) |
|---|---|---|---|
| `truereport.auth.rate_limited` | `truereport_auth_rate_limited_total` | counter | `path` (limiter bucket) |
| `truereport.auth.password_reset` | `truereport_auth_password_reset_total` | counter | `outcome` (requested, requested_unknown, policy_failed, completed, used, invalid) |
| `truereport.auth.scope_selected` | `truereport_auth_scope_selected_total` | counter | `scope` |
| `truereport.signup.request` | `truereport_signup_request_total` | counter | `result` (sent, existing_account, rate_limited) - M7-01 |
| `truereport.signup.verify` | `truereport_signup_verify_total` | counter | `result` (verified, invalid, used) - M7-01 |
| `truereport.signup.complete` | `truereport_signup_complete_total` | counter | `result` (completed, invalid, email_exists) - M7-01 |
| `truereport.first.job.created` | `truereport_first_job_created_total` | counter | `source` (ADMIN, TECHNICIAN) - M7-08, once per organisation, demo tenant excluded |
| `truereport.first.report.published` | `truereport_first_report_published_total` | counter | - - M7-08, once per organisation, demo tenant excluded |
| `truereport.demo.login` | `truereport_demo_login_total` | counter | - - M7-08, sign-ins into the demo tenant |
| `truereport.apikey.auth` | `truereport_apikey_auth_total` | counter | `result` |
| `truereport.sso.login` | `truereport_sso_login_total` | counter | `result` (started, succeeded, failed) |
| `truereport.billing.webhook` | `truereport_billing_webhook_total` | counter | `provider`, `status` (invalid, processed) |
| `truereport.delivery.webhook` | `truereport_delivery_webhook_total` | counter | `status` (invalid + provider status) |
| `truereport.delivery.dead_letter` | `truereport_delivery_dead_letter_total` | counter | - |
| `truereport.sms.sent` | `truereport_sms_sent_total` | counter | - |
| `truereport.sms.failed` | `truereport_sms_failed_total` | counter | `reason` |
| `truereport.whatsapp.sent` | `truereport_whatsapp_sent_total` | counter | - |
| `truereport.whatsapp.failed` | `truereport_whatsapp_failed_total` | counter | `reason` |
| `truereport.webhook.deliveries` | `truereport_webhook_deliveries_total` | counter | `status` (PENDING, SENT, FAILED, DEAD) |
| `truereport.report.generation` | `truereport_report_generation_total` | counter | `status` (ready, failed) |
| `truereport.report.generation.documents` | `truereport_report_generation_documents_total` | counter | `documents` (documents generated per generation; `1` since R1-01 single primary) - R0-01 |
| `truereport.push.sent` | `truereport_push_sent_total` | counter | `platform` |
| `truereport.push.failed` | `truereport_push_failed_total` | counter | `reason` |
| `truereport.push.skipped` | `truereport_push_skipped_total` | counter | `reason` |
| `truereport.push.invalidated` | `truereport_push_invalidated_total` | counter | `platform` |
| `truereport.branding.updated` | `truereport_branding_updated_total` | counter | `field` |
| `truereport.branding.logo_rejected` | `truereport_branding_logo_rejected_total` | counter | `reason` (LOGO_INVALID) |
| `truereport.branding.public_fetches` | `truereport_branding_public_fetches_total` | counter | `branded` (true/false) |
| `legacy.endpoint` | `legacy_endpoint_total` | counter | `path`, `outcome` (served, retired) - M2-05 evidence |
| `truereport.storage.free.bytes` | `truereport_storage_free_bytes` | gauge | - |
| `truereport.storage.capacity.bytes` | `truereport_storage_capacity_bytes` | gauge | - |
| `truereport.storage.application.used.bytes` | `truereport_storage_application_used_bytes` | gauge | - |
| `truereport.errors` | `truereport_errors_total` | counter | `code`, `path` (handler template only) - M6-08, 5xx only |

Standard Actuator families used (no custom code): `http_server_requests_seconds_*`
(`status`, `uri`, `method`, `outcome`), `hikaricp_connections_*`
(`pool`), `jvm_memory_*`, `jvm_gc_pause_seconds_*`, `jvm_threads_live_threads`,
`process_cpu_usage`, `process_uptime_seconds`, `system_cpu_usage`, plus
Prometheus's own `up`.

## 5. Alert routing

`alertmanager.yml` groups by `alertname`, `job`, `severity`; `critical`
alerts get a shorter `group_wait` and `repeat_interval`. The receiver is a
placeholder generic webhook whose URL is read from
`/etc/alertmanager/secrets/webhook-url` (`url_file`) - the file written from
the `ALERT_WEBHOOK_URL` env name in §2. Alertmanager does not expand
environment variables itself.

Inhibition keeps noise down: `TrueReportApiDown` mutes the API symptom alerts,
storage-critical mutes storage-warning, and a missing backup metric mutes the
stale-backup alert. Validate a change with `amtool check-config
alertmanager.yml` (or `docker compose --profile observability run --rm
alertmanager amtool check-config /etc/alertmanager/alertmanager.yml`).

## 6. Alert inventory

| Alert | Severity | Condition (real metric) |
|---|---|---|
| `TrueReportApiDown` | critical | `up{job="truereport-api"} == 0` for 2m |
| `TrueReportApiHigh5xxRate` | warning | 5xx share of `http_server_requests_seconds_count` > 5% for 5m |
| `TrueReportApiHighLatencyP95` | warning | `histogram_quantile(0.95, …http_server_requests_seconds_bucket)` > 2s for 10m |
| `TrueReportDbPoolSaturated` | warning | `hikaricp_connections_active / hikaricp_connections_max` > 90% for 10m |
| `TrueReportDbPoolTimeouts` | warning | `increase(hikaricp_connections_timeout_total[10m]) > 0` |
| `TrueReportStorageFreeLow` | warning | `truereport_storage_free_bytes / truereport_storage_capacity_bytes` < 30% (70% used) for 15m |
| `TrueReportStorageFreeCritical` | critical | same ratio < 15% (85% used) for 5m |
| `TrueReportBackupStale` | critical | `time() - truereport_backup_last_success_timestamp_seconds > 36h` |
| `TrueReportBackupMetricMissing` | warning | `absent(truereport_backup_last_success_timestamp_seconds)` for 1h |
| `TrueReportAuthRateLimitedSpike` | warning | `sum(rate(truereport_auth_rate_limited_total[5m])) > 1` for 10m |
| `TrueReportDeliveryDeadLetter` | warning | `increase(truereport_delivery_dead_letter_total[30m]) > 0` |
| `TrueReportDeliveryWebhookRejected` | warning | `increase(truereport_delivery_webhook_total{status="invalid"}[15m]) > 0` |
| `TrueReportWebhookDeliveryDead` | warning | `increase(truereport_webhook_deliveries_total{status="DEAD"}[30m]) > 0` |
| `TrueReportBillingWebhookInvalid` | warning | `increase(truereport_billing_webhook_total{status="invalid"}[15m]) > 0` |
| `TrueReportReportGenerationFailed` | warning | `increase(truereport_report_generation_total{status="failed"}[15m]) > 0` |
| `TrueReportSignupCaptchaUnavailable` | warning | `sum(rate(truereport_signup_request_total{result="captcha_unavailable"}[15m])) > 0` for 5m - only exists when captcha is enabled and failing |

Thresholds are starting points for the pilot, not SLAs; tune them against
real traffic and record the change in the branch review.

## 7. Backup freshness metric

The M6-02 backup writes `$BACKUP_DIR/.last-success` (UTC timestamp). The
API does not expose it, so `backup-freshness-textfile.sh` converts it into
`truereport_backup_last_success_timestamp_seconds` for a textfile collector:

1. Install the script on the backup host and run it from cron every 5
   minutes (see the header of the script for the exact lines).
2. Scrape `node_exporter` with
   `--collector.textfile.directory=<TEXTFILE_DIR>` (or any exporter that
   serves the textfile directory) and add its target to `prometheus.yml`.
3. Without the collector, `TrueReportBackupMetricMissing` fires after 1h
   instead of silently assuming backups are fine.

## 8. Dashboards

Grafana is provisioned read-only (`allowUiUpdates: false`): change the JSON in
`deploy/observability/grafana/dashboards/`, commit, and restart Grafana.

- **TrueReport API overview** (`truereport-api-overview`): scrape target,
  request rate, 5xx ratio, uptime, requests by HTTP status, latency p95/p99,
  top URIs, JVM memory/GC/threads/CPU, HikariCP pool and acquisition latency.
- **TrueReport business** (`truereport-business`): deliveries by channel and
  outcome, delivery-provider webhooks, org webhook deliveries, billing gateway
  webhooks, auth rate limiting, password-reset outcomes, SSO/API-key auth,
  report generation, push notifications, evidence storage, legacy bridge
  traffic, branding activity, the signup/activation funnel (signup
  requested/verified/completed, first job, first published report, demo
  logins) with the 24h completion ratio, and a text panel listing the metric
  gaps.

Adding a panel or rule is safe only with a real metric: `node
tools/gate_observability.js` (wired into `npm run gate`) extracts every
metric token from the alert expressions and dashboard targets and fails if
it is not registered in the server source, a known Actuator family, or a
committed emitter. It also pins the image tags, loopback binds, secret-file
wiring, provisioning paths and this runbook (every metric and alert above
must be listed here).

## 9. Ops checklist

- [ ] `api-token` and `webhook-url` secret files exist, mode 600, gitignored.
- [ ] Scrape works: `curl -H "Authorization: Bearer <token>" http://127.0.0.1:8080/actuator/prometheus`
      returns text (401/403 = the §3 token problem, not a metrics problem).
- [ ] Prometheus target `truereport-api` is UP and `up == 1`.
- [ ] Both Grafana dashboards load with data (no "No data" on core panels).
- [ ] `amtool check-config` passes; a test alert reaches the webhook.
- [ ] Fault injection on staging: `docker compose stop api` →
      `TrueReportApiDown` fires and resolves after restart; retry-path
      counters move on a seeded dead-letter delivery.
- [ ] Token rotation rehearsed (replace file, next scrape succeeds).
- [ ] Backup textfile collector installed (§7) and `TrueReportBackupStale`
      is provably firable (test with an old marker in staging).
- [ ] Image versions upgraded deliberately (edit the pinned tags, review
      dashboard compatibility) - never `latest`.

## 10. Known gaps and follow-ups

- No `truereport.jobs.*` meters: "all jobs created by source" and job-create
  failure alerts need a meter in the job creation service first (M7-08 added
  only the first-job-per-organisation funnel counter).
- **Onboarding completed is not counted (M7-08):** the M7-03 wizard is
  client-side only (SharedPreferences resume) and emits no server event - an
  onboarding-state endpoint would be needed first.
- **Active-organisation gauge deferred (M7-08):** "orgs with jobs in the last
  30d" has no `created_at`-leading index for a cheap query and a gauge needs a
  scheduled refresh worker (like the storage gauge); a per-scrape DB count was
  rejected.
- **No funnel-drop alert yet:** no defensible threshold exists before pilot
  traffic; only the signup-captcha-outage alert ships.
- No billing sweep/dunning counters: only the gateway webhook is counted.
- No worker-lease metric (M6-05): starvation/expiry is invisible to Prometheus.
- Host disk/memory outside the app's storage gauge needs node_exporter -
  a documented ops addition, not shipped here.
- `/actuator/prometheus` sub-role matcher (§3) - widened to ADMIN+OWNER in
  M6-08; a dedicated long-lived scrape credential is still open.
- Error tracking, log aggregation and the external uptime pinger are M6-08
  (§12).

## 11. Rollback

The profile is additive and isolated from the API:

```bash
cd deploy
docker compose --profile observability stop
# remove everything including the TSDB/Grafana state:
docker compose --profile observability down
docker volume rm truereport_prometheus-data truereport_alertmanager-data truereport_grafana-data
```

No application behaviour depends on the stack. If an alert is noisy but
valid, silence it in Alertmanager for the agreed window rather than deleting
the rule; if it is wrong, fix the rule in the repo (the gate re-checks it).

## 12. Logs, error tracking and uptime (M6-08)

### Log format

The API logs through SLF4J/Logback with no extra logging dependency:

- **Production** keeps Spring Boot's native structured logging:
  `logging.structured.format.console: ecs` (`application-prod.yml`) emits one
  JSON object per line with `@timestamp`, `log.level`, `log.logger`,
  `message`, and **every MDC entry as a top-level field**.
- **MDC fields** (the `logging.pattern.correlation` in `application.yml` shows
  them on the dev console):
  - `requestId` - honoured from `X-Request-Id` only when it is an opaque id
    (`[A-Za-z0-9._:-]{1,64}`), otherwise a generated UUID; echoed in the
    response header and in every ProblemDetail `traceId`.
  - `userId` - the JWT `uid` claim (a UUID) or `api-key:<prefix>`. The JWT
    subject is an email and is never logged.
- **5xx errors** add one `ERROR` line from `DefaultErrorTrackingService`:
  `error tracked code=… status=… path=… requestId=… userId=… type=…` plus the
  stack trace. `path` is the handler template
  (`/api/v1/workshop/jobs/{id}`), never the concrete URI, and exception
  messages are logged as masked copies (emails, bearer tokens, JWTs and
  `key=value` secrets replaced by `PiiSanitizer`).
- **Aggregation:** ship the container's stdout JSON to Loki+Alloy (or journald
  files with rotation), 30-day retention per M6 §C. Nothing in the app depends
  on the aggregator.

### Error tracking

The `ErrorTrackingService` seam has one always-on local sink and an optional
Sentry-compatible HTTP sender (`SentryEnvelopeSender`: the documented envelope
protocol, no SDK):

| Env name | Default | Meaning |
|---|---|---|
| `SENTRY_DSN` | empty | `https://public_key@host[/prefix]/project_id`. Empty = local logs only. Works with hosted Sentry **and** self-hosted GlitchTip - Q91 is a deployment choice, not a code dependency |
| `SENTRY_SAMPLE_RATE` | `1.0` | 0..1 share of tracked errors forwarded (validated at startup) |
| `SENTRY_ENVIRONMENT` | empty | Event `environment` field |
| `APP_VERSION` | empty | Event `release` field (the promoted image version) |

Delivery is fire-and-forget on one daemon thread with a 64-item bounded queue:
a down error backend never blocks a request and drops events instead of
growing memory. The payload carries the bounded path, error code, status,
caller id and request id; the exception message is masked and request bodies
or headers are never included. A blank DSN keeps everything offline
(local-only), which is also how the hermetic tests run.

### Uptime

No new public uptime endpoint: M6 §F adds no API surface and §C/§H name the
external pinger on the existing `/actuator/health`, which stays public
(`200 {"status":"UP"}`; the Caddy edge also lets only that actuator path
through). Point an external pinger (or a cron on a second host - a pinger on
the same host cannot report a dead host) at
`https://<api-host>/actuator/health` every minute and alert after two
consecutive failures. `/actuator/health/readiness` and `/liveness` remain the
deploy healthcheck probes (M6-04).
