# 02 — Platform Admin Audit

*Phase B · HEAD `d844a814` · static audit; rendered UI review BLOCKED (no running backend/DB, no browser target).*

## Surface

45 route path entries in `platform_router.dart`; feature folders at HEAD: `audit, auth, billing, checklist, dashboard, governance, localization, master_library, profile, reference, templates, workshops` (the former `languages` and `documents` folders are gone).

| Area | Routes | Verdict | Status / evidence |
|---|---|---|---|
| Sign-in / unauthorized / 404 | `/signin`, `/unauthorized`, errorBuilder | **KEEP** | Code-verified; guard tests exist. See auth audit (10). |
| Dashboard | `/dashboard` | **KEEP** | Code-verified; served dashboard DTOs. Runtime unverified. |
| Workshops + record | `/workshops`, `new`, `:id`, `:id/edit`, legacy `add-staff`/`register`/`details` redirects | **KEEP** | `WorkshopDtos`, `PlatformWorkshopController`; timezone persists (M0-05). |
| Master library: items | `/checklist/items`, `new`, `:id/edit` | **KEEP** | Versioned item editor; see 06. |
| Categories | `/checklist/categories` | **KEEP** | Draft/activation gate; C1-01 signed off (C0-01 commit). |
| Option sets | `/checklist/option-sets` (Statuses/Enums/Dropdowns redirect into it) | **SIMPLIFY** | Real store; `OPTION_SET_BACKEND_DEFINED` still thrown at `PlatformOptionSetService.java:302`; verify against `option-sets-redesign.md` that each remaining restriction is intentional. |
| Templates | `/checklist/templates`, `:id` | **KEEP** | Maker-checker; see templates audit (06/15). |
| Config health | `/checklist/health` (+ legacy `/config-health`) | **KEEP** | Governance read surface. |
| Translation desk | `/configuration/translations` | **KEEP** (content scope) | Static UI strings are now bundled (L-track); desk remains for dynamic content. |
| Reference taxonomy reads | `/reference/*` via providers | **KEEP** | Statuses/enums served to all apps. |
| Reference writes | same controller | **SIMPLIFY** | `ReferenceService` still answers `backendDefinedCodes()` on create/retire (lines 128,154,178,200) while the endpoints stay exposed. |
| Report document types | `/reports/document-types` (legacy `/document-types`) | **SUPERSEDED** | R4-01 retired the module: backend answers **410 DOCUMENT_TYPE_RETIRED**. Route retained for bookmarks. |
| Profile + admins | `/profile`, `/profile/admins` | **KEEP** | Includes password change. |
| Languages | `/settings/languages` (legacy `/languages`) | **REMOVED** | L5 legacy-localization removal: no `languages` feature folder at HEAD; language selection is bundled en/ar/es/fr. The old module is gone, matching the earlier audit's recommendation. |
| Billing console | `/billing/:id` | **KEEP** | M3-07 present. Vendor gateway is a seam (Q79 outstanding). |
| Audit log | `/audit-log` | **KEEP** | Paged, filters, export. |
| Legacy redirects | `/master-library*`, `/data-catalogues`, `/equipment`, `/configuration/statuses|enums|dropdowns`, `/configuration/transitions` | **KEEP** | Intentional no-404 bookmark safety (`platform_router.dart` redirect table). |

## Findings

| ID | Severity | Finding |
|---|---|---|
| PA-01 | P3 | Reference write endpoints remain exposed but always reject (dead surface); consolidate or remove with the O/M2 cleanup. |
| PA-02 | P3 | Legacy redirect routes outnumber real routes ~1:3; harmless but the router is a growing compatibility table. |
| PA-03 | P2 | M6-09 notes the org export/delete **console UI is a follow-up** — the data-rights API exists with no platform screen. A commercial launch needs an operator surface for GDPR-style requests. |

## Not verifiable here

Every screen's rendered state (empty/loading/error, RTL, responsiveness) needs a running stack; Playwright review is BLOCKED. Recorded as such, not as passing.
