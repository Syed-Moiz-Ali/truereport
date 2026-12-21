# 07 - M4 White-Label & Branding Audit

Audited at HEAD `5f914e2`. Plan source: `M4-white-label.md`, ADR-4.
Backend evidence: `inventory/surefire-summary.tsv`; client: app suites green
(workshop 504, technician 748, platform 556, auth package 78).

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M4-01 | Brand schema + logo storage | `V177__organisation_brand.sql` applied; `BrandAssetServiceTest` 12/12, `OrganisationBrandPersistenceTest` 1/1 green; logo stored under the org prefix | VERIFIED_COMPLETE |
| M4-02 | Branding endpoints + contrast validation | `OrgBrandingApiIntegrationTest` 3/3, `PublicBrandingApiIntegrationTest` 5/5, `BrandContrastTest` 6/6, `BrandResolverTest` 8/8, `OrgBrandingServiceTest` 13/13, `BrandProfileTest` 8/8 green; cross-tenant logo isolation asserted (`OrgBrandingApiIntegrationTest.java:326,347`) | VERIFIED_COMPLETE |
| M4-03 | Runtime theming engine | `BrandTheme`/`AppBrandColors` merge in the client; tenant-branding tests in the green auth package suite; unbranded defaults = current tokens | VERIFIED_COMPLETE (client suites) |
| M4-04 | Subdomain resolution + web title/favicon | Client host parsing `parseTenantSlug` tested (auth suite); public branding endpoint by slug exists and requires no subdomain (`PublicBrandingController.java:25`). **Deviation:** no server-side `Host -> slug` servlet filter (M4 §E and card step) exists in `server/src/main/java`; resolution is client-side only. Deployment (DNS/TLS) also pending Q86 | PARTIALLY_IMPLEMENTED |
| M4-05 | PDF + public page + email parameterisation | `BrandedReportRenderTest` 4/4, `PublicReportPdfRenderTest` 3/3 green; branded vs default diff = brand fields only | VERIFIED_COMPLETE |
| M4-06 | Settings split org vs branch | Workshop settings tests (4 roles, org vs branch content, no cross-level writes) in the green workshop suite | VERIFIED_COMPLETE |
| M4-07 | Client brand sweep + golden re-baseline | `TrueReport` literals remaining in client libs are: platform app surfaces (`pt_shell.dart:358`), the design-system default constant (`brand_theme.dart:10`), frozen generated l10n, dev-only `ui_gallery`, and comments. No tenant-facing hardcoded brand outside the allowlist | VERIFIED_COMPLETE |

## Tenant isolation

- A second org never sees another org's logo (`OrgBrandingApiIntegrationTest.java:326`).
- Updating one org's brand never touches another (`:347`).
- Effective brand resolution is per token org (`BrandResolver`), branch inherits org
  (no branch override columns exist) - matches ADR-4.

## Gaps

- **BRND-01 (LOW)** - the planned server-side subdomain filter is absent;
  client-side host parsing covers the presentation use case but any non-Flutter
  client (or server-rendered page) has no host->org resolution. Deployment of
  wildcard DNS/TLS is externally pending.
