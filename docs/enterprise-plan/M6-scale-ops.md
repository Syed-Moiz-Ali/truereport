Status: DRAFT, last updated 2026-12-10

# MODULE M6 — Scale, Security Hardening, Monitoring, DevOps

Hosting fixed: own-server Docker Compose, filesystem storage, MySQL
(decisions #4/#10). M6 makes that single-server shape operable and safe;
multi-instance scaling is prepared (leases, externalised limits) but the
second instance is triggered by metrics, not built speculatively.

## A. Current state (verified)

- Deploy: Compose = MySQL 8.4 + LibreTranslate (internal) + API, only API port
  published (`deploy/docker-compose.yml`, read in full earlier); **no reverse
  proxy, no TLS** shipped; personal-server systemd variant exists.
- Backup: manual only — `mysqldump` + copy storage volume
  (`deploy/README.md:97-98`). No automation, no restore drill on record.
- CI: tests (post M0-09 assumed) but **no image build/publish/deploy job**;
  `server/Dockerfile` builds with `-DskipTests` (`:7`).
- Observability partial: Actuator `health,info,prometheus` exposed
  (`application.yml:55-56`, `application-prod.yml:22-23`) — prometheus locked
  down in M0; ECS JSON console logging in prod (`application-prod.yml:32-35`);
  error responses never leak stack traces (`application.yml:9-10`).
  **No** error tracking, tracing, log aggregation, alerting, dashboards (gaps verified earlier).
- Schedulers in-process, no locking found: delivery 2s
  (`DeliveryScheduler.java:19`), report generation 16s-class (`ReportGenerationScheduler.java:17`,
  fixed-delay 2000ms), translation 15s (`ContentTranslationWorker.java:96`),
  retention cron (`RetentionService.java:50`), storage metrics 60s
  (`StorageMetrics.java:46`).
- Rate limits in-memory per instance: public-report filter map
  (`PublicReportRateLimitFilter.java:25`), M0-07 auth limiter (planned same way),
  M5 API-key limiter.
- Retention: prod profile enables it (`application-prod.yml:64-65`); base config
  defaults off (`application.yml:121`) — per-org policy does not exist.
- Storage guards: disk-quota defaults 50MB object / 20GB total / 1GB min-free
  (`FileSystemObjectStorage.java:48-50`); prod guard requires persistent volume.

## B. Gap list

| Kind | Items |
|---|---|
| Missing | Reverse proxy/TLS (blocks M4-04 subdomains); automated backups; staging; image pipeline; dashboards/alerts/error-tracking; worker leases; per-org retention + export/delete; pen-test pack |
| Partial | Metrics exposed but unvisualised; logs ECS-shaped but unaggregated; retention engine exists without per-org policy |
| Needs refactor | Scheduler claim logic (each worker's SQL to be read in M6-05); in-memory limiters (externalise at >1 instance) |
| Keep as is | Compose topology (db/libretranslate/api) + named volumes; prod guard filesystem rule |

## C. Target design + sizing proposal

Single production host, hardened edge:
- **Reverse proxy** (Caddy recommended: automatic ACME incl. wildcard via DNS-01)
  in front: wildcard TLS `*.{domain}`, HTTP→HTTPS, body limit **≥50MB**
  (decision #10), security headers, `/actuator/prometheus` reachable only from
  monitoring network, legacy-host + org-subdomain routing (M4-04 dependency).
- **Backups:** nightly encrypted dumps (DB + storage volume tar), AES-256 with
  key in ops vault (never in repo), 14 daily + 4 weekly retained, copied off-host
  (second location/provider — founder confirms target, Q91). **RPO 24h / RTO 4h**
  proposed targets; quarterly restore drill timed and recorded.
- **Staging:** second Compose project on same or sister host (`staging` profile:
  separate DB/volume/ports, seed-lite data, synthetic org) — every release deploys
  to staging automatically before prod promotion.
- **Pipeline:** CI builds multi-arch images on tag → registry (GHCR or private) →
  staging deploy → smoke suite → manual prod promotion (same artifacts), rollback =
  previous image tag + previous config snapshot.
- **Observability:** Prometheus (already exposed) + Grafana dashboards (jobs funnel,
  delivery, storage by org prefix, auth failures, JVM/DB); alertmanager rules
  (disk >80%, API 5xx >1% 10m, scheduler lag, dead-letter webhooks >0, backup failure);
  error tracking self-hosted (GlitchTip proposed — founder confirm Q92);
  logs: ECS JSON → local aggregation (Loki+Alloy or journald files + rotation) with
  30d retention; uptime check external pinger on `/actuator/health`.
- **Sizing proposal (pilot):** 4 vCPU / 16 GB RAM / 200 GB NVMe own server;
  growth triggers: sustained CPU >70% peak, report-generation queue lag >5m,
  storage >120 GB → disk expand first (cheapest), then vertical scale, then
  second instance (only after M6-05/06 done).

## D. Data model (Flyway V180+ only if needed)

| Version | Change | Spec |
|---|---|---|
| V180 | Per-org retention | `organisations.retention_days INT NULL` (NULL=default 365 proposed), `evidence_retention_days INT NULL` — consumed by existing RetentionService (mechanics unchanged) |
| V181 | Legacy drops (evidence-gated, M2-05 windows) | Drop `audit_events` (after M2 unification + freeze period), drop `platform_admin` boolean (after role sync verified ≥1 release), drop legacy job tables (`inspection_jobs` etc.) only after M2-05 410 window + row-count zero/frozen confirmation. Each DROP its own migration + pre-drop count assertion in test |
| V182 | Worker lease columns (if workers can't claim via existing status rows) | Per-worker `next_run_at/lease` additions **only where** M6-05's read finds no safe claim pattern — expected: none (status-flip claims suffice); recorded here so implementer doesn't invent columns |

## E. Backend design

- **Worker leases (B-G6):** read each worker's claim SQL first (delivery, report
  generation, translation, retention, storage-metrics, M3 dunning, M5 webhook
  deliverer). Pattern per worker: `UPDATE … SET status='RUNNING', lease_until=now+10m
  WHERE id IN (SELECT id … WHERE status='QUEUED' AND (lease expired) ORDER BY … LIMIT n FOR UPDATE)`
  + heartbeat not needed at current job sizes. Exactly-once not required; at-least-once + idempotent handlers is the contract (all handlers already idempotent-ish via status checks — verify per worker in card).
- **Externalised limits (only when instance #2 exists):** move M0-07 auth limiter,
  public-report limiter, API-key limiter to Redis (new Compose service) with
  local fallback to in-memory if Redis down (fail-open for public report, fail-closed for auth).
- **Export/delete (PDPL/GDPR-shaped):** `DataExportService`: per-org export job →
  zip (org/brands/users/jobs CSV+JSON, evidence files manifest + files, invoices PDFs)
  stored under `orgs/{oid}/exports/` with 7-day expiry link; `OrgDeletionService`:
  soft-delete org → 30d grace (login blocked, public links 404 after grace) →
  hard delete rows in FK order + files; backups age out naturally (documented residual).
  Audit both actions (M2 unified audit). This is an engineering feature, not legal advice.

## F. API contract

No new public endpoints except: platform-only `GET /platform/organisations/{oid}/export`
(start export), `POST /platform/organisations/{oid}/delete` (confirm token = org slug typed),
`GET …/export/{jobId}` status. All OWNER-only (support read shows status).

## G. Business rules (testable)

1. Backups: nightly job success recorded; missing >36h → alert. Restore drill ≤ once/quarter, timed vs RTO 4h.
2. Proxy: HTTP→HTTPS redirect; HSTS; body >50MB → 413 from proxy before app.
3. Worker lease: two instances processing same queue → each item claimed once (test with 2 test instances/threads).
4. Retention per org: NULL = platform default (365d proposed — founder/legal confirm); evidence retention separately configurable; legal hold flag (org column `retention_hold` boolean) blocks deletion entirely.
5. Export/delete: export contains only that org's data (isolation test with 2 orgs); delete cascades files+rows; public links 404 post-hard-delete; backups retain ≤ rotation window (disclosed).
6. Legacy drops (V181): each requires its evidence artifact (counter zero / row count) attached to migration PR description — migration itself asserts counts and fails loudly if non-zero unexpectedly.

## H. Background jobs / events / schedulers

New: backup job (cron in host, not app), dunning/storage snapshots exist (M3),
worker leases (above), Prometheus scrape (15s), uptime pinger (external/cron).
No new in-app schedulers in M6 except lease claims inside existing workers.

## I. Client work per app

None functional. Platform app gains org record sections: storage usage, retention
settings (days + legal hold), export/delete actions (OWNER only, confirm dialogs).
Workshops/tech admins: no M6 screens (suspended/retention copy keys only if M3 banners need them).

## J. Security checklist (pen-test readiness pack)

☐ Secret rotation runbook rehearsed (M0 procedure) quarterly ☐ Dependency+image scans in CI (Trivy or equiv.) ☐ Authz matrix tests (M2 §L) green ☐ Rate limits at proxy + app ☐ TLS config A-rated (proxy) ☐ Backups encrypted + restore drill record ☐ Error pages leak nothing (`application.yml:9-10` already) ☐ Public-report rate limiter + token entropy review ☐ Pen-test scope doc: auth, tenancy isolation, file upload, public links, webhooks, API keys — rules of engagement + test tenants ☐ PDPL/GDPR: DPA template, subprocessor list (host, SMTP, translator, payment), breach runbook (72h notification path) ☐ Break-glass OWNER procedure (M2 appendix) tested

## K. Observability

As §C: dashboards (API latency/5xx, job funnel by status, report-gen lag, delivery outcomes,
storage by org top-10, auth failures, DB pool), alerts §C list, error tracking (GlitchTip,
Q92), uptime 1-min checks on health + public report path, log aggregation 30d.

## L. Tests

- **Restore drill test (staging):** backup → wipe staging DB/volume → restore → smoke (login, job list, evidence download, public link).
- **Lease test:** 2 concurrent workers, 100 items → each processed ≥1, none lost, duplicates idempotent.
- **Proxy test:** >50MB upload passes proxy; HTTP redirects; wildcard cert covers `{slug}` host (staging DNS).
- **Export/delete isolation:** 2-org fixture → export A contains no B ids; delete A → B untouched, A links 404.
- **Migration safety:** V181 drops assert zero-count preconditions (test with seeded legacy rows fails loudly).

## M. Rollout

Order: M6-01 proxy/TLS (**unblocks M4-04** — schedule before M4 web work) → M6-02 backups →
M6-04 pipeline → M6-03 staging → M6-05 leases → M6-07/08 observability → M6-09 retention/export/delete →
M6-10 legacy drops (evidence-gated) → M6-11 pen-test pack (pre-pilot) → M6-12 growth review (quarterly).
Disk-full guardrails from day one: alerts at 70/85% (§K), FS min-free guard already in prod guard.

## N. Acceptance criteria

☐ Wildcard TLS on staging+prod; subdomain host serves branded app (M4-04 unblocked) ☐ Nightly encrypted backup + timed restore drill recorded (≤RTO 4h) ☐ Staging auto-deploy from same artifacts; prod promotion manual one-step ☐ Dashboards+alerts firing on seeded faults in staging ☐ Two-instance lease test passes (or documented single-instance constraint with alert) ☐ Export/delete per-org proven incl. isolation ☐ Legacy drops only with evidence artifacts attached ☐ Pen-test pack complete; scan findings triaged

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M6-01 | Reverse proxy + wildcard TLS/DNS (Q86) | Caddy (or nginx) in Compose: wildcard cert via DNS-01, HTTPS redirect, ≥50MB body, security headers, private actuator | `deploy/docker-compose.yml`; M4-04 needs | compose proxy service; DNS records (ops) | Wildcard cert issuance test on staging host; hosts: legacy + `{slug}` both terminate |
| M6-02 | Automated encrypted backups + restore drill | Nightly DB+storage, off-host copy, quarterly drill (RPO 24h/RTO 4h) | `deploy/README.md:97-98`; volumes list | backup scripts + cron/systemd timer; drill runbook | Encrypt (age/gpg), retention 14d+4w, restore timing logged |
| M6-03 | Staging environment | Parity compose overlay (own DB/volumes/ports, seed-lite org) | compose file; seeders | `deploy/staging` overlay | Smoke suite against staging; data-seeding script |
| M6-04 | Image pipeline + deploy promotion | CI build/push on tag → staging → prod promote, rollback by digest | `.github/workflows/ci.yml`; `server/Dockerfile` | CI jobs; deploy script | Same artifact all envs; healthcheck-gated promotion; previous-digest rollback |
| M6-05 | Worker leases (B-G6) | Claim-safe schedulers for multi-instance | each worker's claim SQL (5+2 workers: delivery, report-gen, translation, retention, storage, dunning, webhook deliverer) | worker claim updates | Lease pattern §E per worker; concurrency test |
| M6-06 | Externalised rate limits (on 2nd instance) | Redis-backed auth/public/API-key limiters | filters: PublicReportRateLimitFilter, M0-07, M5 api-key | Redis service + limiter adapters | Fail-open public / fail-closed auth semantics; only when scaling triggers fire |
| M6-07 | Dashboards + alerting | Prometheus→Grafana dashboards + alert rules (§K) | actuator exposure `application.yml:55-56` | monitoring compose profile; dashboard JSON | Dashboards §K; alertmanager rules; fault-injection check on staging |
| M6-08 | Error tracking + log aggregation + uptime | GlitchTip (Q92), Loki/journald aggregation 30d, external uptime | ECS logging `application-prod.yml:32-35` | services + SDK wiring (env-gated) | Sample error captured end-to-end (client+server); uptime ping public path |
| M6-09 | Retention defaults + PDPL/GDPR export/delete | V180 org retention cols; export/delete services (§E/F) | RetentionService; org storage prefixes | Flyway V180; backend services; platform UI | §G.5 rules; isolation tests; legal-hold flag |
| M6-10 | Legacy drops after evidence (V181) | Drop audit_events/platform_admin-bool/legacy job tables | M2-05 evidence; M2-02 audit cutover | Flyway V181 migrations | Count assertions in migration tests; one table per migration |
| M6-11 | Pen-test readiness pack | §J checklist executed; scans in CI; RoE + test tenants | M2 authz matrix tests | CI scan jobs; docs/security/ | Trivy in CI; scope doc; break-glass drill |
| M6-12 | Storage growth + sizing review (quarterly ops card) | Headroom report vs triggers §C | StorageMetrics output | ops runbook entry | Record sizes/growth; expand-disk or scale decision logged |

Dependencies: M6-01 **before M4-04** (sequence M4 accordingly); M6-02 before pilot data;
M6-05 before any 2nd instance; M6-10 after M2-05 evidence; M6-11 before first enterprise pilot.
**Explicitly not in M6:** app features (M1–M5/M7), multi-region (own-server decision stands).

## FOUNDER CHECKLIST APPENDED 2026-12-10 (M6 ops decisions before build)

1. **Off-host backup target (Q90):** name the second location/provider and who
   holds the encryption key (password manager/vault) — M6-02 cannot start without it.
2. **DNS provider must support DNS-01 wildcard** (`*.{domain}` ACME) — confirm
   current registrar/DNS supports it, or migrate DNS (Q86 execution detail).
3. **Legal confirmation:** retention defaults (365d proposed, Q92) and UAE PDPL
   posture (export/delete duties, 72h breach path) confirmed with accountant/counsel
   before M6-09 defaults ship.
4. **Restore owner:** name who performs/attends a restore when the founder is
   unreachable (runbook must be executable by that person alone; drill it).
5. **Disclose backup residual in Terms:** deleted-org data persists in backups
   until rotation expiry (M6-09 §G) — customer-facing terms must say so plainly.
