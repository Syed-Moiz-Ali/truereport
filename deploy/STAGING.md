# Staging environment (M6-03)

A second, isolated Compose project on the same (or a sister) host, layered
on the production stack file:

```
deploy/docker-compose.yml            # the real stack (db, libretranslate, api, proxy)
deploy/docker-compose.staging.yml    # staging overlay (project, volumes, mailpit, seed)
deploy/staging.env                  # host-specific values (gitignored, from the .example)
```

Staging has its own project name, database, volumes, ports, certificate
directory and mail capture. It shares only the code and the Dockerfile with
production.

| Shipped in the repo (M6-03) | Founder / ops action |
|---|---|
| Staging Compose overlay + env template + this runbook | The staging host, DNS records and staging wildcard certificate |
| Mailpit capture; seed toggle names; image-tag hook | Filling `staging.env` (fresh secrets, staging-only seed password) |
| `tools/gate_staging_config.js` config gate | Running bring-up, smoke and the restore drill on the host |

The actual staging host is ops: nothing here provisions it.

## 1. Isolation rules

- Always pass **both** `-f` files and `--env-file staging.env`. Running plain
  `docker compose` in `deploy/` targets the production project `truereport`.
- The staging project is `truereport-staging` with volumes named
  `truereport-staging-*` - production data is never mounted.
- Ports are distinct from production: `8080`/`8443` (proxy), `18080` (API,
  loopback), `18025` (Mailpit, loopback), `13306` (MySQL, loopback).
- Every secret is generated fresh for staging. Never copy `deploy/.env`.
- Staging never receives un-anonymised production data (section 9).

## 2. Prerequisites

- Docker with the Compose v2 plugin on the staging host.
- Staging DNS: `staging.your-domain.com` and `*.staging.your-domain.com`
  pointing at the host (the wildcard covers exactly one label), and a
  certificate for both names issued the M6-01 way (DNS-01) - see
  [`REVERSE-PROXY.md`](REVERSE-PROXY.md) section 2-3.
- The certificate files placed in `TLS_DIR` (`./proxy/certs-staging` by
  default); they stay outside git.
- Free host ports: `8080`, `8443`, `18080`, `18025`, `13306`.

## 3. Configure

```powershell
cd deploy
Copy-Item staging.env.example staging.env
```

Fill `staging.env`:

- `APEX_DOMAIN`, `PUBLIC_BASE_URL`, `CORS_ALLOWED_ORIGINS` - staging hosts
  under `staging.` only, never the production apex/API.
- `JWT_SECRET`, `APP_ENCRYPTION_KEY`, `DELIVERY_WEBHOOK_SECRET`,
  `DB_PASSWORD`, `DB_ROOT_PASSWORD` - fresh values
  (`openssl rand -base64 32`), not production's.
- `STAGING_DEV_SEED_PASSWORD` - staging-only seed password.
- `TLS_DIR` - the staging certificate directory.

`staging.env` holds secrets: it is gitignored and never committed.

## 4. Bring-up

```bash
cd deploy
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml \
  --profile edge up -d --build
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml logs -f api
```

The `edge` profile starts Caddy for the staging hosts; `API_BIND=127.0.0.1`
keeps the API off the public interface (no TLS bypass) and
`TRUSTED_PROXY_HOPS=1` lets rate limits see the real client IP (M0-07).

## 5. Migrate

Flyway runs automatically when the API starts (`spring.flyway` is on in
every profile); there is no separate migrate step and never an edit to an
applied migration. Confirm the schema is current:

```bash
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml logs api | grep -i flyway
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml exec db \
  sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -u root truereport_staging -e "SELECT version, success FROM flyway_schema_history ORDER BY installed_rank DESC LIMIT 3"'
```

A failed migration leaves the API down; fix forward (a new migration), never
by mutating the applied one.

## 6. Seed

The dev seeders (`DevDataInitializer`, `DemoDataSeeder`) only exist under
the `dev` profile, and the production guard refuses seed data - so staging
runs `STAGING_SPRING_PROFILES=dev` (the default) when seeding. Set:

```dotenv
STAGING_DEV_SEED_ENABLED=true
STAGING_DEV_SEED_PASSWORD=<staging-only password>
```

then recreate the API (`... up -d api`). Seeded users (password =
`STAGING_DEV_SEED_PASSWORD`): `admin.a@truereport.test` (workshop admin),
`tech.a@truereport.test` (technician), `admin.b@truereport.test`,
`platform@truereport.test` and `platform.b@truereport.test` (platform owners).
Workshop A also gets the default checklist and a few demo jobs.

The seed is idempotent (it checks the known emails and only adds jobs to an
empty workshop), so leaving it on is safe; set
`STAGING_DEV_SEED_ENABLED=false` after the first boot for a stable dataset.

Parity boot: `STAGING_SPRING_PROFILES=prod` runs the production profile (and
its `ProductionSafetyGuard`) with the seed disabled - use it to test
production-profile startup, not for seeded smoke tests.

## 7. Smoke

```powershell
# API direct (loopback)
curl.exe -s http://127.0.0.1:18080/actuator/health

# Proxy: HTTP redirects to HTTPS, both staging hosts terminate
curl.exe -sI -H "Host: staging.your-domain.com" http://127.0.0.1:8080/actuator/health
curl.exe -sk --resolve staging.your-domain.com:8443:127.0.0.1 https://staging.your-domain.com:8443/actuator/health
curl.exe -sk --resolve tenant.staging.your-domain.com:8443:127.0.0.1 https://tenant.staging.your-domain.com:8443/actuator/health

# Mail capture is up (UI and API are the same server)
curl.exe -s http://127.0.0.1:18025/api/v1/messages

# Seeded sign-in (the password comes from the environment, never the docs)
curl.exe -s -X POST http://127.0.0.1:18080/api/v1/auth/login `
  -H "Content-Type: application/json" `
  -d "{\"email\":\"admin.a@truereport.test\",\"password\":\"$env:STAGING_DEV_SEED_PASSWORD\"}"
```

Expected: `200`/`UP` for health, `308` for the HTTP request, both HTTPS hosts
terminate with the staging certificate, Mailpit answers with a JSON message
list, and sign-in returns a token pair. Any email the flow sends shows up in
Mailpit (`http://127.0.0.1:18025`) and nowhere else.

The Playwright journeys (GO-LIVE-GATE LC9, harness `tools/e2e`) run against
this environment once the host exists.

## 8. Data refresh policy

Staging data is disposable and synthetic:

- **Default: seed-only** (section 6). Reset by wiping the staging volumes
  and re-seeding: `... down -v` then bring-up + seed.
- **Optional: anonymised production snapshot** for realistic volume. Take a
  production backup (M6-02), decrypt it on a trusted admin machine, then
  anonymise BEFORE restoring: replace customer names/emails/phones, plates
  and VINs, delete sessions/refresh tokens/API keys, and scrub or drop stored
  evidence. Rotate every staging secret afterwards. A raw production dump
  must never be restored into staging.
- **Restore drill (M6 spec section L):** back up staging (M6-02 scripts in
  direct MySQL mode, `MYSQL_HOST=127.0.0.1`), wipe the staging database,
  restore, then run the section 7 smoke. Record the timing against RTO 4h in
  `deploy/BACKUP-RESTORE.md`'s drill record.

## 9. Promotion to production

The pipeline is M6-04's card; this repository only fixes the staging side of
the contract:

1. CI/M6-04 builds the candidate image once and pushes it with a
   commit/tag-derived tag (never `latest` for a deploy).
2. Staging deploys that exact tag/digest via `TRUEREPORT_API_IMAGE` in
   `staging.env` (`... pull api` or `up -d`), then runs the smoke suite.
3. Production promotes the SAME digest manually (one step), with the
   previous digest recorded for rollback.

Until M6-04 lands, bring-up builds the image from source (`--build`); the
tag hook above is already in the overlay so the pipeline only has to push and
set the name.

## 10. Teardown

```bash
cd deploy
# Stop containers, keep volumes:
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml --profile edge down
# Wipe staging data too (irreversible; staging only):
docker compose --env-file staging.env \
  -f docker-compose.yml -f docker-compose.staging.yml --profile edge down -v
docker volume ls | grep truereport-staging   # must be empty after -v
```

## 11. Rollback and known limits

- **Rollback staging:** redeploy the previous `TRUEREPORT_API_IMAGE` tag
  (`... up -d api`), or `down` - staging has no customers. Config rollback is
  `git checkout -- deploy` (or revert the commit) plus a bring-up.
- **Production is never touched** by any of the above: separate project,
  volumes, ports and database.
- `docker compose config` cannot run in the repo's Windows dev environment
  (no Docker); the file shape is enforced by `node tools/gate_staging_config.js`
  (`npm run gate`) and runtime verification is ops.
- Staging shares the host with production: disk is shared, ports must stay
  distinct, and the host's capacity must cover both stacks.
- The `dev` profile is a documented staging divergence (seed data); use the
  `prod` parity boot when testing production-profile behaviour.
- Mailpit stores captured mail in the container only - it is lost on
  recreate, which is fine for staging.
