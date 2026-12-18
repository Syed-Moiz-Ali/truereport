# Reverse proxy, wildcard DNS and TLS (M6-01)

The edge is **Caddy** in `deploy/docker-compose.yml` (profile `edge`, config
`deploy/proxy/Caddyfile`). It terminates TLS for the apex and every tenant
subdomain with a wildcard certificate, redirects HTTP to HTTPS, caps request
bodies at 60MB and forwards to `api:8080` with the original `Host` header.

What this card ships vs. what ops must do:

| Shipped in the repo (M6-01) | Founder / ops action |
|---|---|
| Caddy service + Caddyfile + env names | DNS records (apex + wildcard) |
| Certificate mount layout + HTTP→HTTPS + security headers | Wildcard certificate issuance and renewal (DNS-01) |
| Body limit, Host passthrough, private actuator | Deploying the edge and verifying on the real host |
| `tools/gate_proxy_config.js` config gate | Keeping the certificate outside the repo |

Subdomain **resolution** in the app is M4-04's change; the proxy only makes
sure `Host` arrives untouched and the wildcard host terminates.

## 1. Prerequisites

- A domain and a DNS provider that supports **DNS-01** records (TXT
  `_acme-challenge`) via API or manual entry. If the current registrar does not,
  migrate DNS first (M6 spec founder checklist #2, open-questions Q86).
- The server's public IP, ports 80 and 443 (TCP; 443/UDP optional for HTTP/3)
  reachable.
- An ACME client on the host for issuance: `certbot` with a DNS plugin,
  `acme.sh`, or any client that supports DNS-01.

## 2. DNS records

Create both records at the DNS provider (TTL 300–600 while testing):

| Name | Type | Value |
|---|---|---|
| `your-domain.com` (apex) | `A` | server public IPv4 |
| `*.your-domain.com` | `A` (or `CNAME` to the apex) | server public IPv4 |
| `your-domain.com` (apex) | `AAAA` | server public IPv6, if used |
| `*.your-domain.com` | `AAAA` | server public IPv6, if used |

The wildcard record covers exactly **one label** (`acme.your-domain.com`); it
does not cover the apex and does not cover `a.b.your-domain.com`. Both the
apex and the wildcard record are required.

Verify before touching the certificate:

```powershell
Resolve-DnsName your-domain.com
Resolve-DnsName tenant.your-domain.com
```

## 3. Wildcard certificate (DNS-01)

A wildcard certificate can only be issued via the **DNS-01** challenge, so
issuance needs API access to (or manual entry at) the DNS provider. The
certificate must carry **both** names as SANs: `your-domain.com` and
`*.your-domain.com` (a wildcard does not cover the apex).

Example with certbot and a DNS plugin (provider-specific plugin name):

```bash
certbot certonly \
  --dns-cloudflare --dns-cloudflare-credentials /etc/letsencrypt/cloudflare.ini \
  -d 'your-domain.com' -d '*.your-domain.com'
```

Example with acme.sh:

```bash
acme.sh --issue --dns dns_cf -d 'your-domain.com' -d '*.your-domain.com'
```

Then place the files where the proxy mounts them (paths are env names, see
`deploy/.env.example`; never commit them):

```
deploy/proxy/certs/fullchain.pem   # certificate + intermediates
deploy/proxy/certs/privkey.pem     # private key
```

`TLS_DIR` is the host directory (default `./proxy/certs`); `TLS_CERT_PATH` and
`TLS_KEY_PATH` are the paths inside the proxy container (defaults
`/etc/caddy/certs/fullchain.pem` and `/etc/caddy/certs/privkey.pem`).

Renewal: run the ACME client from a cron job / systemd timer, then reload the
proxy so it picks up the new files:

```bash
docker compose --profile edge restart proxy
```

Alternative (not shipped): Caddy can do DNS-01 itself, but the official
`caddy` image has no DNS provider modules - it needs a custom image built with
the provider plugin (`xcaddy build --with github.com/caddy-dns/<provider>`)
and `acme_dns`/`tls { dns ... }` config. The mounted-certificate path above is
the supported one.

## 4. Environment

In `deploy/.env` (see `deploy/.env.example`), at minimum:

```
APEX_DOMAIN=your-domain.com
TLS_DIR=./proxy/certs
PUBLIC_BASE_URL=https://api.your-domain.com
CORS_ALLOWED_ORIGINS=https://admin.your-domain.com
API_BIND=127.0.0.1
TRUSTED_PROXY_HOPS=1
```

`API_BIND=127.0.0.1` keeps the API off the public interface (no TLS bypass);
`TRUSTED_PROXY_HOPS=1` lets rate limits see the real client IP through the one
proxy hop (M0-07). Both keep their previous defaults when unset.

## 5. Start

```powershell
cd deploy
docker compose --profile edge up -d --build
docker compose logs -f proxy
```

The proxy starts even if the API is restarting (it waits for the API health
check). If the certificate files are missing or unreadable Caddy exits - check
the logs.

## 6. Verify

```powershell
# Config parses (inside the running container):
docker compose --profile edge exec proxy caddy validate `
  --config /etc/caddy/Caddyfile --adapter caddyfile

# HTTP redirects to HTTPS:
curl.exe -sI http://your-domain.com/actuator/health

# Apex and a tenant subdomain both terminate (200 from the API):
curl.exe -sI https://your-domain.com/actuator/health
curl.exe -sI https://tenant.your-domain.com/actuator/health

# The certificate covers both names:
curl.exe -v https://tenant.your-domain.com/actuator/health 2>&1 | Select-String -Pattern 'subject|issuer|SSL certificate verify'

# Actuator is private: Prometheus is not served through the edge (404):
curl.exe -sI https://your-domain.com/actuator/prometheus

# Body limit: a 61MB dummy request is rejected by the proxy (413) before the API:
fsutil file createnew big.bin 63963136
curl.exe -s -o NUL -w "%{http_code}" -X POST --data-binary "@big.bin" `
  -H "Content-Type: application/octet-stream" https://your-domain.com/api/v1/health-probe
```

Expected: `308` for the HTTP request, `200` for health, a certificate for
both names, `404` for Prometheus, `413` for the oversized body (a 50MB body
reaches the API and gets the API's own answer, e.g. `401`/`404`, never `413`).

## 7. Rollback

1. Stop the proxy: `docker compose --profile edge stop proxy`. The API port
   binding still serves direct traffic if `API_BIND` is not loopback; set
   `API_BIND=0.0.0.0` (or `127.0.0.1` for local-only) and
   `TRUSTED_PROXY_HOPS=0`, then `docker compose up -d api`.
2. Revert config: `git checkout -- deploy/docker-compose.yml deploy/proxy`
   (or `git revert` the M6-01 commit) and `docker compose up -d`.
3. Certificate rollback: keep a copy of the previous `fullchain.pem` /
   `privkey.pem` before replacing them; restore the copy and restart the proxy.
4. DNS rollback: point the records back (or delete the wildcard) - wait out the
   TTL. HSTS is cached by browsers for up to a year after the first HTTPS
   response, so test on a staging host before enabling it on the real apex.

## 8. Marketing site on the apex (M7-05)

`marketing/` is a static site (no build step) mounted read-only into the proxy
at `/srv/marketing`. On the apex only, the `@apexMarketing` matcher in the
Caddyfile serves the known static assets with `file_server`; every other path
(`/api/*`, report links, `/reset-password`, ...) and every tenant subdomain
keeps proxying to the API exactly as before.
`tools/gate_marketing_site.js` keeps the asset list in sync with the folder.

- Edit files in `marketing/` and restart the proxy
  (`docker compose --profile edge restart proxy`) - the bind mount is
  read-only, so no image rebuild is needed.
- The pricing page reads `GET /api/v1/public/plans` from the same origin (the
  apex proxies `/api/*`), so no CORS configuration is required.
- Q97: the apex domain is a founder decision - `marketing/config.js` uses the
  `your-domain.com` placeholder until it lands.
- Adding a page or asset requires adding its path to the `@apexMarketing`
  matcher; the gate fails otherwise.

## 9. Known limits

- `docker compose config` and `caddy validate` cannot run in this repo's
  Windows dev environment (no Docker or Caddy installed); the config shape is
  enforced by `node tools/gate_proxy_config.js` (`npm run gate`), and the
  runtime checks above are the ops verification.
- The app does not read the subdomain yet (M4-04); until it does, every host
  serves the same API.
- The proxy does not cache responses; static report assets keep their own
  `Cache-Control` from the API.
- Spring reads `X-Forwarded-*` only when configured (`TRUSTED_PROXY_HOPS` for
  the rate-limit IP resolver). If redirects or absolute URLs ever need the
  forwarded scheme, set `SERVER_FORWARD_HEADERS_STRATEGY=framework` on the API
  and re-verify - it is not enabled by default.
