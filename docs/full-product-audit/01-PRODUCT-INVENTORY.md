# 01 — Product Inventory

*Phase A · 2026-12-20 · HEAD `d844a814`*

## Applications

| App | Path | Lib files / lines | Test files / lines | Role |
|---|---|---|---|---|
| Platform Admin | `client/apps/platform_admin_app` | 106 / 46,939 | 64 / 23,457 | Master library, workshops, languages, audit, billing console |
| Workshop Admin | `client/apps/workshop_admin_app` | 113 / 34,853 | 72 / 22,698 | Jobs, review, publish, staff, templates, billing screens |
| Technician | `client/apps/technician_app` | 170 / 35,187 | 93 / 31,002 | Assigned/self-created jobs, inspection execution, offline sync |
| UI gallery | `client/apps/ui_gallery` | 12 / 2,604 | 0 | Design-system gallery, not a product app |
| **`admin_app`** | `client/apps/admin_app` | **0** (only `.dart_tool`) | 0 | **Stale empty directory** — contradicts any app list that omits this fact (finding D-01) |

Public surfaces: customer report page (`/r/**`, `/report/**` permitAll GET in `SecurityConfig`), reset-password page (`/reset-password`), marketing site (M7-05 work present in docs/deploy), public report assets under `public-report/`.

## Shared Flutter packages (10)

`api_client` · `auth` · `core` · `design_system` · `domain` · `l10n` · `offline_sync` · `reference_data` · `template_editor` · `video_compress`

`template_editor` is not listed in CLAUDE.md (finding D-02). `offline_sync` exists as a shared package; the technician app also carries its own `src/offline/` store.

## Backend (Spring Boot 4.1.2, Java 25)

- 575 main Java files · 56 `@RestController`s · **361 endpoint mappings** · 12 scheduled methods.
- Packages (23): billing, dataprivacy, delivery, demo, dev, documents, governance, identity, inspections, jobs, localization, masterdata, media, push, reference, reports, seed, shared, technician, templates, tenancy, webhook (+ application class).
- Largest packages by file count: shared 101, identity 86, masterdata 58, billing 43, reports 43, delivery 38, tenancy 35, templates 29, localization 27, jobs 23.

## Persistence

- **MySQL 8.4** (Flyway MySQL dialect; CI Testcontainers MySQL). The audit brief's PostgreSQL assumption is incorrect.
- 106 migrations (92 SQL + 14 Java), max `V200__evidence_customer_visibility.sql`, next free V201.
- **132 distinct tables** created across live SQL migrations, including org model (`organisations`, `organisation_memberships`, `organisation_membership_branches`), billing (`plans`, `subscriptions`, `invoices`, `payment_records`, `usage_counters`), jobs (`platform_jobs`, `platform_job_checklists`, `platform_job_results`, `platform_job_signatures`, `platform_job_status_history`), inspection snapshots (`inspection_jobs`, `inspection_item_snapshots`, `inspection_final_snapshots`), templates with stages (`platform_template_stages`, `platform_template_item_stages`), reports (`report_versions`, `report_artifacts`, `platform_report_documents`), delivery/webhooks, push (`device_tokens`), data privacy (`org_data_export_jobs`, `org_data_delete_requests`), worker leases, rate-limit buckets.

## Roles and permissions

Domain roles: `TECHNICIAN`, `WORKSHOP_ADMIN`, `AREA_MANAGER`, `ORG_ADMIN`, `ORG_OWNER`, `PLATFORM_ADMIN`; platform sub-role split (M2-01) adds owner/billing/support distinctions enforced by matchers (`SecurityConfig` `PLATFORM_OWNER`, billing paths, support read-only). Org permissions via `CurrentUser.requireOrgPermission(...)`.

## Background processes (12 `@Scheduled` methods, worker-leased per M6-05)

Content translation worker, report generation, delivery/webhook dispatch, billing suspension sweep, dunning/rollover, retention purge, demo-org refresh, plus supporting schedulers.

## External integrations

SMTP mail (`MailService`), LibreTranslate sidecar (compose), outbound webhooks (signed, SSRF-guarded), push provider seam (`device_tokens`), SSO config surfaces (`organisation_sso_configs`), payment gateway **seam only** (vendor pick Q79 outstanding).

## Deployment and CI

`deploy/` (16 entries): `docker-compose.yml`, `docker-compose.staging.yml`, reverse proxy, observability, backup + `BACKUP-RESTORE.md`, promote scripts, personal-server runbook, image pipeline, staging env examples. CI: `.github/workflows/ci.yml` + `nightly.yml`; repo gates `npm run gate` (PASS at HEAD, 0 findings).

## Documentation

`docs/` (16 dirs): enterprise-plan (M0–M7, L, O, C, TPL, R, T cards + decisions + open questions + issue register), QA evidence (fulltest, audit-2026-12, demo-2026-12, loc-simplification), releases, redesign, contracts, api, invariants, repo_map (stale), project brief, SUPPORT.

## Inventory findings

| ID | Finding | Severity |
|---|---|---|
| D-01 | `client/apps/admin_app` is an empty stale directory listed as an app by directory discovery | P3 |
| D-02 | CLAUDE.md package/backend lists are stale (`template_editor`, billing/push/webhook/dataprivacy/demo missing) | P3 |
| D-03 | `docs/repo_map.md` last scanned 2026-11-30 at `4f7ccfb`, 20 days and many commits behind HEAD | P2 (misleads every audit) |
| D-04 | Audit brief says PostgreSQL; product is MySQL 8.4 | P3 (brief assumption) |
