# TrueReport marketing site (M7-05)

Static landing and pricing pages for `your-domain.com` - plain HTML, CSS and
JavaScript, no framework and no build step. Everything is served as-is.

| File | Purpose |
|---|---|
| `index.html` | Landing page: hero, value props, offline + report features, CTA |
| `pricing.html` | Pricing page - plan cards fetched from the API at runtime |
| `about.html`, `contact.html` | Minimal supporting pages |
| `help.html`, `help/*.html` | Help centre index and articles (getting started, first job, technicians, templates, billing, FAQ) |
| `support.html` | Support process: channels, response target, escalation, status placeholder, security disclosure |
| `terms.html`, `privacy.html`, `dpa.html` | Legal templates - **DRAFT**, founder/legal review required before publication |
| `styles.css` | The whole design system (tokens, layout, components) |
| `app.js` | Sign-up CTA wiring + the pricing fetch/render/fallback |
| `config.js` | Runtime constants: apex domain, API base, signup URL |
| `favicon.svg` | Placeholder brand mark |

## Pricing is DB-driven

The pricing page calls `GET /api/v1/public/plans` (public, read-only) and
renders whatever the plan catalogue in the database contains - a price edited
in the platform billing console changes the page with no deploy. Each card
shows the price in AED **excluding VAT** plus the VAT rate from the plan row.

If the API is unreachable (offline, proxy down) the page keeps its fallback
message with a contact link and a retry button; it never shows stale or
invented prices. Without JavaScript the fallback is what remains - by design.

## Configuration - Q97

`config.js` carries the placeholder `your-domain.com`. **Q97 (the real apex
domain) is a founder decision**: fill it in `config.js` (and `APEX_DOMAIN` in
`deploy/.env`) when the domain is chosen. The static sign-up hrefs in the HTML
carry the same placeholder so CTAs work without JavaScript; `app.js` overrides
them from `config.signupUrl` at runtime. `signupUrl` points at the workshop
app's `/signup` route (M7-03).

`apiBaseUrl` is empty on purpose: the site and the API share the apex origin,
so the pricing fetch is same-origin and needs no CORS.

## Legal pages are drafts (M7-06)

`terms.html`, `privacy.html` and `dpa.html` are **templates**, not published legal
documents. Each page carries a DRAFT banner and marks every unconfirmed
paragraph with `[FOUNDER-LEGAL]`; placeholders like `[COMPANY LEGAL NAME]`,
`[ADDRESS]` and `[JURISDICTION]` are deliberate. The content is written from the
product's real data practices (data classification, encryption, the retention
registry, backup rotation, subprocessor categories), but the legal positions -
governing law, liability, transfer mechanism, breach runbook - are founder and
counsel decisions (Q92, Q94). Do not remove the banner or publish a page before
a lawyer has reviewed it and the version date is set.

The help centre (`help.html` and `help/*.html`) is product documentation and can
be published as-is; it describes the shipped flows.

## Support process (M7-07)

`support.html` is the public support page: contact channels, the
1-business-day first-response target (an aspiration, explicitly not a
contractual service level), the escalation path, the service-status
placeholder and the responsible security-disclosure route. The internal
playbook is `docs/SUPPORT.md` (triage levels, reply templates, engineering
escalation, data requests, disclosure).

The mailbox addresses (`support@`, `sales@`, `security@`) still use the
`your-domain.com` placeholder. **Q98 (support mailbox address + published
response target) is a founder decision** - the playbook marks every SLA as TBD
until it lands, and the workshop app reads the mailbox from
`--dart-define=SUPPORT_EMAIL` (default `support@your-domain.com`).

## Local preview

Any static file server works; open the folder, not a single file (links and
the API base are relative):

```powershell
npx serve marketing
# or
python -m http.server 8080 --directory marketing
```

Pricing needs the Spring Boot API on the same origin (or set
`apiBaseUrl: 'http://localhost:8080'` temporarily in `config.js`).

## Serving (deploy)

The Caddy edge in `deploy/docker-compose.yml` mounts this folder read-only at
`/srv/marketing`. On the **apex host only**, a path matcher in
`deploy/proxy/Caddyfile` serves the known static assets from there
(`file_server`); every other path - `/api/*`, report links, `/reset-password` -
keeps proxying to the API exactly as before. Tenant subdomains are untouched
(they stay fully proxied).

When adding a page or asset, add it to the `@apexMarketing` path list in the
Caddyfile - `node tools/gate_marketing_site.js` fails until the list covers
every top-level file, so the site and the route list cannot drift apart.

## Checks

```powershell
node --test marketing/test/site.test.js   # HTML balance, links, a11y basics, pricing wiring
node tools/gate_marketing_site.js         # no trackers/secrets/inline code, endpoint in sync, Caddy serves it
npm run gate                             # all repo gates
```

No analytics, no external fonts, no CDN scripts: the site is fully
self-contained and the gate rejects any third-party resource.
