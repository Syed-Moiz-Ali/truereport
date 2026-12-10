Status: DRAFT, last updated 2026-12-10

# MODULE M4 — White-Label: Organisation Brand Profile, Runtime Theming, Subdomain, PDF/Email Branding

Preconditions: M1 (org model, slug, JWT v2), M3 (billing untouched by M4).
Fixed inputs: brand owned by ORGANISATION, inherited by branches (per-branch
overrides deferred); one binary per app, dynamic in-app branding after login;
subdomain `{org-slug}` only in v1; no per-tenant store builds; platform-owned
surfaces (platform_admin app, platform billing console) keep TrueReport brand.
**M4 must not touch billing logic (M3).**

## A. Current state (verified) — every hardcoded brand site (E-01)

Client (lib):
- `packages/auth/lib/src/signin/signin_mark.dart:14` (default `'TrueReport'`), `signin_copy.dart:20`
- `apps/technician_app/lib/src/ui/pit_brand.dart:37`
- `packages/design_system/lib/src/components/shell/shell_identity_strip.dart:63`,
  `.../components/technician_shell.dart:43`
- Platform: `components/shell/platform_identity_strip.dart:136,583`, `ui/pt_shell.dart:300,979`,
  `components/platform_shell_sheets.dart:448`
- Workshop: `ui/ws_shell.dart:274,563`
- Palettes: `pt_palette.dart:17`, `ws_palette.dart:17`, `pit_tokens.dart:21` (all accent `0xFF006C49`);
  generated tokens `design_system/lib/src/generated/tokens.g.dart:31,53-61` from
  `design_system/tokens/tokens.json:50,57,59,290`; `AppBrandColors` theme extension exists
  (`design_system/lib/src/tokens.dart:753,1034` — existing seam for runtime override).

Web shells: `<title>` at `apps/*/web/index.html:32` (all three), apple-mobile title `:26`
(platform's is literally `platform_admin_app`), static `favicon.png` + `icons/Icon-*.png` +
`manifest.json` per app (contents **NOT VERIFIABLE** this pass — treat as static brand assets).

Server templates:
- `templates/report/public-report.html:39,607` (`brand__name` TrueReport spans)
- `templates/report/print-report.html:27,71,437` (`#006C49` brand CSS), `:1008` footer content,
  `:1035` cover brand, `:1111,1238,1813` workshop-name interpolation with TrueReport fallback text,
  `:1130,1314,1458,1534,1611,1745,1775` TrueReport™ footers, `:1870` closing brand, `:1889` page-footer brand
- Email sender global default `reports@truereport.local` (`application.yml:135`)
- JWT issuer/audience: platform-owned by design — **stays TrueReport** (not tenant data).

Missing entirely: brand storage, logo upload, per-org subdomain routing
(single `PUBLIC_BASE_URL`, e.g. `DeliveryService.java:342`), runtime theme override,
pre-login brand resolution.

## B. Gap list

| Kind | Items |
|---|---|
| Missing | Brand profile schema/storage; logo pipeline; contrast validation; subdomain→org resolution; public branding endpoint; PDF/email parameterisation |
| Partial | `AppBrandColors` ThemeExtension exists but is static; workshop name interpolates in PDF templates (name only) |
| Needs refactor | 12+ client brand literals (list §A); 3 palettes duplicating accent; PDF CSS literals incl. `@page` footer content; global email From |
| Keep as is | Platform surfaces keep TrueReport (platform_admin app, billing console, JWT issuer) |

## C. Target design

Brand profile lives on the **organisation** (columns §D). Resolution order:
subdomain (`{slug}.host`, web) → org from token (apps, post-login) → platform
default (legacy host / platform app). Runtime theming: after login (and on web
pre-login via public branding endpoint), the client merges brand colors into
the existing `AppBrandColors` extension and swaps wordmark/logo/title/favicon;
unbranded orgs render today's TrueReport look pixel-identical (defaults = current
tokens, so first rollout changes zero goldens for unbranded orgs). PDFs/emails
take brand from the job's org at render time. Legacy host keeps working forever
(R-3): tokens resolve by token value regardless of host; new links mint on the
org subdomain when branded, else legacy host.

## D. Data model (Flyway V174+; renumber by merge order after M3's V170–V173)

| Version | Change | Spec |
|---|---|---|
| V174 | `organisations` brand columns (expand) | `brand_name VARCHAR(120) NULL`, `logo_key VARCHAR(255) NULL`, `primary_color CHAR(7) NULL`, `accent_color CHAR(7) NULL`, `support_email VARCHAR(320) NULL`. NULL = inherit platform default (no backfill needed; unbranded orgs unchanged) |
| V174 | Logo storage | ObjectStorage key `orgs/{oid}/brand/logo.{ext}` (M1 org prefix); validation server-side: png/jpg only v1, ≤2MB, dimensions ≤1024×1024 (**UNCLEAR** svg: excluded v1 — script-injection surface in PDFs) |

No enforce step needed (all nullable by design). Rollback: clear columns = revert to default branding.

## E. Backend design

- `OrgBrandingService` (tenancy or new `branding/` slice): validate colors
  (`#RRGGBB`), compute WCAG contrast ratios (primary vs white ≥4.5 for text use;
  accent vs white/black ≥3.0 for large/UI use) — reject below-minimum with 422
  listing ratios; logo sniffing (magic bytes, reuse media inspector pattern);
  store via ObjectStorage; audit `BRAND_UPDATED`/`BRAND_LOGO_CHANGED` (M2 unified writer).
- `PublicBrandingController`: `GET /api/v1/public/branding?slug={slug}` permitAll,
  cacheable (ETag), returns `{brandName, logoUrl, primaryColor, accentColor, supportEmail}`
  or platform defaults for unknown slug (never 404 — pre-login must not leak/branch).
  Logo served via short-lived signed path or public-read key under org prefix (decide in card; default: authenticated-by-obscurity key + `Cache-Control: public, max-age=86400` — **UNCLEAR** acceptance, founder may prefer signed).
- **Subdomain resolution:** servlet filter maps `Host: {slug}.domain` → `organisationSlug`
  request attribute; client web apps read it (host parse in Dart `Uri.base`) and call public
  branding endpoint during bootstrap (before sign-in paint — bootstrap gate exists,
  `UiMessageBootstrap`). API auth unchanged (JWT oid remains source of truth post-login;
  subdomain is presentation + convenience org preselection only).
- **PDF parameterisation:** report model gains `brand{name,logoDataUri,primary,accent}`;
  `print-report.html` literals (§A lines) become `th:text`/inline-style from model;
  `@page` footer `@bottom-left content` set via generated `<style>` block per render
  (CSS content cannot read Thymeleaf vars directly — generated style string is the seam).
  `public-report.html:39,607` spans likewise. Workshop name interpolation already exists — keep.
- **Email:** From display-name = org brand_name (fallback TrueReport); address stays the
  platform relay (`application.yml:135`) v1 (per-org sending domains/SPF/DKIM deferred);
  subject/body greeting uses brand name where templates already interpolate workshop.
- **Password-reset links (M0 flow):** always legacy `PUBLIC_BASE_URL` host (multi-org
  ambiguity rule from pre-mortem §7), never subdomain.

## F. API contract

| Endpoint | Auth | Request → Response | Errors |
|---|---|---|---|
| `GET /api/v1/public/branding?slug=` | public | brand DTO or platform defaults (200 always) | — |
| `GET /api/v1/org/branding` | ORG scope (OWNER/ADMIN read; AREA_MANAGER read-only inheritance visible) | brand DTO + resolved-effective values | 404 neutral |
| `PUT /api/v1/org/branding` | ORG_OWNER/ORG_ADMIN | `{brandName?, primaryColor?, accentColor?, supportEmail?}` → updated DTO | 422 contrast/format with ratios in problem extensions |
| `POST /api/v1/org/branding/logo` | ORG_OWNER/ORG_ADMIN | multipart image → logoKey + url | 422 `LOGO_INVALID` (type/size/dimensions) |
| `DELETE /api/v1/org/branding/logo` | ORG_OWNER/ORG_ADMIN | clears logo_key (file deleted async) | 404 neutral |

## G. Business rules (testable)

1. Brand belongs to org; branches always inherit in v1 (no branch columns exist to override).
2. Unbranded org (all NULL) renders byte-identical TrueReport defaults.
3. Colors rejected if contrast below §E minimums (422 with computed ratios).
4. Logo: png/jpg ≤2MB ≤1024px; stored only under org prefix; replaced atomically (new key, old deleted after commit).
5. Slug immutable after first public link (M1 rule) — branding never changes slug.
6. Legacy host links/tokens resolve identically to subdomain links (R-3 test).
7. Platform surfaces never take tenant brand (platform app theme untouched).
8. Brand edits audit-logged with before/after (no logo bytes in audit payload).

## H. Background jobs / events / schedulers

None new. Old-logo deletion piggybacks retention scheduler (M6 pattern) — or synchronous delete post-commit in M4-01 (choose sync, small files).

## I. Client work per app

| App | Changes |
|---|---|
| workshop_admin | Settings split (W-G10): **Organisation** section (brand form: name, colors w/ live preview swatches, logo upload, support email — OWNER/ADMIN only) + existing branch settings below; shell identity strip shows org logo+brand name instead of workshop-name text when branded; switcher shows org brand |
| technician | Post-login brand: sign-in screen mark + app title use org brand (from token oid → branding fetch cached in Drift `local_store` beside session); shell wordmark (`pit_brand`) paramterised; offline: last-fetched brand persists (no network on shift-start needed) |
| platform_admin | **Unchanged branding** (TrueReport always); org record gains read-only brand summary (from M2 console) so owner sees tenant presentation |

Web specifics: after bootstrap brand fetch → `document.title`, favicon link swap
(data-URI or served logo), `manifest.json` name/short_name remain static v1
(PWA install name stays TrueReport — noted limitation; per-org manifests deferred).

## J. Security and tenancy

- Public branding endpoint exposes only presentation fields (name/colors/logo/support email) — same data as on public report pages; slug enumeration harmless.
- Writes require ORG scope + OWNER/ADMIN (§F); logo upload magic-byte inspected (media inspector pattern), never served as active content (nosniff + content-type from sniffed type).
- Subdomain is **not** an auth signal: token oid governs data; mismatched subdomain vs token oid → token wins, UI warns (card M4-04).

## K. Observability

Counters: `branding.updated{field}`, `branding.logo_rejected{reason}`, `branding.public_fetches{branded}`.

## L. Tests

- Contrast unit: known pairs (pass/fail boundary) incl. current `#006C49` passes.
- PDF golden: same job rendered unbranded vs branded → two fixture orgs, diff shows only brand fields; `@page` footer updated.
- Host resolution integration: `Host: {slug}.test` → public branding branded; unknown slug → defaults 200; legacy host link still resolves (R-3).
- Client goldens: sign-in + shell in default vs branded fixture orgs (re-baseline reviewed per-screen, R-6); workshop settings brand form states (invalid color, logo rejected).
- Authz: AREA_MANAGER PUT branding → 403; TECHNICIAN GET org branding → 403 (public endpoint is the tech path).

## M. Rollout

Order: M4-01 schema+storage → M4-02 validation+endpoints → M4-03 client theming (3 apps) →
M4-04 subdomain+web → M4-05 PDF/email → M4-06 settings screens → M4-07 goldens/hygiene sweep.
Env: none new (host derived from `PUBLIC_BASE_URL` domain). Rollback: clear brand columns (NULL = default look); code revert safe (defaults identical).

## N. Acceptance criteria

☐ Every §A site parameterised or explicitly platform-owned (grep `TrueReport` in lib = allowlist only: platform app + tests) ☐ Branded demo org: web sign-in, workshop shell, technician sign-in, PDF, public page, email all show org brand; unbranded org pixel-identical to today ☐ Contrast rejections measured ☐ Legacy-host and subdomain links both resolve (R-3 test) ☐ AREA_MANAGER/TECHNICIAN cannot edit brand ☐ Goldens re-baselined with diff review recorded

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M4-01 | Brand schema + logo storage | V174 columns; org-prefix logo put/get/delete + validation | `organisations` (M1 V160); ObjectStorage impls; media inspector | Flyway V174; tenancy branding service | Columns §D; sniff+size/dimension caps; replace-atomic; audit events |
| M4-02 | Branding endpoints + contrast validation | Public/org GET, PUT, logo POST/DELETE (§F) | FileSystemObjectStorage caps; problem types | controllers + validator | Contrast math §E; ETag cache on public GET; role gates |
| M4-03 | Runtime theming engine | Brand → AppBrandColors override + fallbacks | `tokens.dart:753,1034`; app theme entry points (tech `app.dart:35`, workshop `app.dart:32`, platform excluded) | design_system + both apps | Merge brand into extension at bootstrap; defaults = current tokens; test unbranded = zero diff |
| M4-04 | Subdomain resolution + web title/favicon | Host→slug→brand before sign-in; legacy dual-resolve | web index.html ×3; bootstrap gate; `PublicBaseUrlGuard` | web bootstrap JS/Dart; server filter | Host parse, branding fetch, title/favicon swap; token links host-agnostic test |
| M4-05 | PDF + public page + email parameterisation | Every §A server literal from brand model | print/public templates (lines §A); ReportPdfService/Chromium | templates + report model + mail sender name | Model vars; generated @page style; From display-name = brand; golden PDFs ×2 orgs |
| M4-06 | Settings split + brand screens | Org section (edit) vs branch (view) (W-G10) | workshop settings page; staff dossier patterns | workshop app settings | Brand form w/ preview + logo upload; role gating; suspended-org read-only |
| M4-07 | Client brand sweep + golden re-baseline | Zero §A literals left; hygiene allowlist empty (E-01/R-6) | verification-pass brand list | all apps lib | Parameterise remaining sites (signin marks, identity strips, titles); per-screen golden diffs reviewed |

Dependencies: M4-01 before M4-02/05; M4-03 before M4-06/07; M4-04 independent of theming
engine order-wise but shares bootstrap seam — sequence M4-03 → M4-04.
**Explicitly not in M4:** billing changes (M3), per-branch overrides, custom domains,
per-tenant store builds, platform-app branding.

## NOTES APPENDED 2026-12-10 (founder review)

1. **Logo serving — founder decision needed, recommended default: public-read
   with 1-day cache** (`Cache-Control: public, max-age=86400` + ETag on the
   public branding endpoint; signed URLs only if founder prefers). Recorded as
   open-questions Q81 (already tracked); M4-02 implements the default unless
   founder overrides before M4 starts.
2. **Infra precondition for M4-04 (new, also M6):** wildcard DNS
   (`*.{domain}`) and a wildcard TLS certificate on the own-server Compose
   setup, with a reverse proxy in front (none shipped today). Tracked as
   open-questions Q86; M6 spec must include the proxy/TLS card. Subdomain
   work must not start until DNS+cert exist.
3. **Recorded limitations (by design):** PWA manifest name/icons stay static
   TrueReport in v1 (install name not per-org); no per-org email sending
   domain (org display-name only — future paid add-on, SPF/DKIM per org);
   SVG logos excluded (png/jpg only, Q82).
