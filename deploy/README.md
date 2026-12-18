# Server deployment

Two supported paths:

1. **Personal server, no Docker** → [`personal-server/README.md`](personal-server/README.md)
   (systemd units for Linux, `run-api.ps1` for Windows).
2. **Docker Compose** (optional) → this file.

For a personal server the non-Docker path is the recommended one: it runs the
JAR and LibreTranslate directly, with no container runtime to maintain.

The content translation worker needs LibreTranslate in both cases:

```
MySQL  ──  API (Spring Boot)  ──  LibreTranslate
                  │                     │
                  └──── local / private network ────┘
```

LibreTranslate should listen on `127.0.0.1:5000` (personal server) or stay on
the private compose network. Without the edge proxy only the API port is
public; with it (M6-01) 80/443 are the public entry points.

## Docker Compose (optional)

The rest of this file describes the Docker path. If you are not using Docker,
stop here and follow [`personal-server/README.md`](personal-server/README.md).

## 1. Configure

```powershell
cd deploy
Copy-Item .env.example .env
```

Fill `.env`:

- `DB_PASSWORD`, `DB_ROOT_PASSWORD`
- `JWT_SECRET` and `APP_ENCRYPTION_KEY` — each must be base64 32 bytes:
  ```powershell
  openssl rand -base64 32
  ```
- `PUBLIC_BASE_URL` — **required**, the public HTTPS origin customers open
  (e.g. `https://api.your-domain.com`). The container refuses to start without
  it; there is no localhost fallback. `CORS_ALLOWED_ORIGINS`
- `LIBRETRANSLATE_LANGUAGES` — must cover the languages that are LIVE in
  the product. Current default: `en,es,fr,ar,de`.

## 2. Start

```powershell
docker compose up -d --build
docker compose logs -f api
```

The API waits for MySQL and LibreTranslate health checks before starting.

The **first translation** downloads the Argos model for the language pair
(about 100 MB per pair). Watch it once:

```powershell
docker compose logs -f libretranslate
```

Models are stored in the `libretranslate-models` volume, so redeploys do not
download them again.

### Edge proxy (HTTPS, M6-01)

The `edge` profile adds Caddy on 80/443 with the wildcard certificate mounted
from the host. It needs `APEX_DOMAIN` and the certificate files in `.env`:

```powershell
docker compose --profile edge up -d --build
docker compose logs -f proxy
```

With the proxy on, set `API_BIND=127.0.0.1` and `TRUSTED_PROXY_HOPS=1` in
`.env` and recreate the API (`docker compose up -d api`), so the proxy is the
only public entry point. The apex also serves the static marketing site from
`marketing/` (M7-05); tenant subdomains stay fully proxied. DNS, wildcard
certificate issuance and rollback are covered in
[`REVERSE-PROXY.md`](REVERSE-PROXY.md).

## 3. Verify

```powershell
# LibreTranslate is up and has the expected languages
docker compose exec api curl -s http://libretranslate:5000/languages

# Real translation through the private network
docker compose exec api curl -s -X POST http://libretranslate:5000/translate `
  -H "Content-Type: application/json" `
  -d '{"q":"Measure the tyre tread depth.","source":"en","target":"es","format":"text"}'

# API health
curl.exe http://localhost:8080/actuator/health
```

The API log should contain:

```
Content translation provider: libretranslate
```

If it says `fake`, the `I18N_TRANSLATION_PROVIDER` environment variable did not
reach the container — check `docker compose config`.

## 4. Operations

| Task | Command |
|---|---|
| Restart API only | `docker compose restart api` |
| Rebuild after code changes | `docker compose up -d --build api` |
| Backup database | `deploy/backup/backup.sh` — encrypted, retained, off-host hook ([BACKUP-RESTORE.md](BACKUP-RESTORE.md)) |
| Backup uploaded evidence | `STORAGE_BACKUP=api deploy/backup/backup.sh` (or copy the `truereport-storage` volume) |
| Restore drill | `deploy/backup/restore-drill.sh` ([BACKUP-RESTORE.md](BACKUP-RESTORE.md)) |
| Add a language | make it LIVE in Platform Admin, add it to `LIBRETRANSLATE_LANGUAGES`, then `docker compose up -d libretranslate` (jobs queued before the model exists resume on their own) |

## Using an existing MySQL

Delete/comment the `db` service and point the API at your database:

```yaml
DB_URL: jdbc:mysql://your-db-host:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8
DB_USER: ...
DB_PASSWORD: ...
```

Remove the `depends_on: db` entry and the `db` health condition too.

## Upload limits and reverse proxy

The API accepts evidence uploads up to 50MB: prod multipart is 50MB per file /
55MB per request (`MULTIPART_MAX_FILE_SIZE` / `MULTIPART_MAX_REQUEST_SIZE`) and
the binary evidence PUTs are capped by `EVIDENCE_MAX_BYTES` (default 50MB).

The edge reverse proxy (Caddy) ships in this stack under the `edge` profile
(M6-01): it caps request bodies at 60MB, above both app caps, so the API stays
the enforcement point. Any other proxy or tunnel in front of the API MUST
allow a request body of at least 50MB or evidence uploads fail before they
reach the API (nginx: `client_max_body_size 50m;` plus a raised
`proxy_read_timeout`). Full runbook (DNS, wildcard certificate, verification,
rollback): [`REVERSE-PROXY.md`](REVERSE-PROXY.md).

## Staging (M6-03)

A second, isolated Compose project for pre-production checks (own project
name, database, volumes, ports, certificate directory and a Mailpit capture
service - no staging email leaves the host):

```powershell
cd deploy
Copy-Item staging.env.example staging.env   # then fill it
docker compose --env-file staging.env `
  -f docker-compose.yml -f docker-compose.staging.yml --profile edge up -d --build
```

Never run it with `deploy/.env`: staging always passes `staging.env`. Full
runbook (bring-up, migrate, seed, smoke, data refresh, promotion, teardown):
[`STAGING.md`](STAGING.md).

## Image pipeline and promotion (M6-04)

CI builds the server image once and pushes it to the configured registry;
staging and production promote the same artifact by digest with
[`promote.ps1`](promote.ps1) / [`promote.sh`](promote.sh). Build, registry
configuration (variable/secret names), staging -> verify -> production flow,
approval owner and rollback: [`IMAGE-PIPELINE.md`](IMAGE-PIPELINE.md).

## Observability (M6-07)

The optional `observability` profile adds Prometheus, Alertmanager and
Grafana with the alert rules and dashboards provisioned from
`deploy/observability/`:

```powershell
docker compose --profile observability up -d
```

Scrape authentication, dashboards, alert routing, the backup-freshness
metric and the ops checklist: [`OBSERVABILITY.md`](OBSERVABILITY.md).

## Security notes

- LibreTranslate has **no authentication** in this setup. It is intentionally
  not published to the host; keep it on the internal network.
- If you must expose it, enable API keys (`LT_API_KEYS=true`) and set
  `LIBRETRANSLATE_API_KEY` for the API.
- Pin `libretranslate/libretranslate` to a version (currently `v1.10.0`) and
  upgrade deliberately.
- The engine is CPU-based; no GPU is required. Translations are batched by the
  worker (`batch-size: 20` toward LibreTranslate).
