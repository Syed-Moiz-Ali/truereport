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
| `deploy/observability/prometheus/alerts.yml` | 15 alert rules (API, DB pool, storage, backups, auth, delivery, webhooks, billing, reports) |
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

## 3. Scrape authentication (PLATFORM_ADMIN)

The endpoint is private twice over:

- **Edge:** `deploy/proxy/Caddyfile` answers 404 for `/actuator/*` except
  `/actuator/health`, so Prometheus must live on the internal compose network
  and scrape `api:8080`.
- **Application:** `SecurityConfig` still enforces
  `hasRole("PLATFORM_ADMIN")` on `/actuator/prometheus` inside that network.
  Network location alone does not authenticate a request.

`prometheus.yml` therefore sends a bearer token read from
`/etc/prometheus/secrets/api-token` (`authorization.credentials_file`).
Prometheus re-reads the file on every scrape, so rotation is replacing the
file - no restart.

**Known block (documented, not fixed here).** Per the M2-01 matcher split,
`/actuator/prometheus` kept the legacy `PLATFORM_ADMIN` matcher while the rest
of `/api/v1/platform/**` moved to sub-roles. Consequences:

- A token carrying `PLATFORM_OWNER` / `PLATFORM_BILLING` / `PLATFORM_SUPPORT_RO`
  gets **403** on this endpoint (the legacy grace only maps
  `PLATFORM_ADMIN` → `PLATFORM_OWNER`, not the reverse).
- Only a legacy `PLATFORM_ADMIN` token works today. Access tokens are short
  lived (`JWT_ACCESS_TTL`, 15m in prod), so a scrape token must be refreshed
  by a small ops cron (login as the platform service account, write the file
  atomically, before expiry) or the endpoint matcher must be widened in a
  follow-up card.
- Until a valid token exists, the scrape returns 401/403, `up` is 0 and
  `TrueReportApiDown` fires. That is intentional: a silent no-data dashboard
  is worse than a loud alert.

This card deliberately does **not** change security. The follow-up is to
widen the matcher to the platform sub-roles and issue a dedicated scrape
credential.

## 4. Metric inventory

Only these names exist. Every custom meter is registered in
`server/src/main/java`; the gate derives this list from the source, so the
table and the code cannot drift.

| Code name | Prometheus series | Type | Tags (values from code) |
|---|---|---|---|
| `truereport.auth.rate_limited` | `truereport_auth_rate_limited_total` | counter | `path` (limiter bucket) |
| `truereport.auth.password_reset` | `truereport_auth_password_reset_total` | counter | `outcome` (requested, requested_unknown, policy_failed, completed, used, invalid) |
| `truereport.auth.scope_selected` | `truereport_auth_scope_selected_total` | counter | `scope` |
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
  traffic, branding activity, and a text panel listing the metric gaps.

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

- No `truereport.jobs.*` meters: "jobs created by source" and job-create
  failure alerts need a meter in the job creation service first.
- No billing sweep/dunning counters: only the gateway webhook is counted.
- No worker-lease metric (M6-05): starvation/expiry is invisible to Prometheus.
- Host disk/memory outside the app's storage gauge needs node_exporter -
  a documented ops addition, not shipped here.
- `/actuator/prometheus` sub-role matcher (§3) - follow-up security card.
- Error tracking, log aggregation and the external uptime pinger are M6-08.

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
