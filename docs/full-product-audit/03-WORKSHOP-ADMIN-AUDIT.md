# 03 — Workshop Admin Audit

*Phase B · HEAD `d844a814` · static audit; rendered UI review BLOCKED.*

## Surface

24 route entries; features: `auth, home, jobs, notifications, onboarding, overview, reports, settings, staff, templates`.

| Area | Routes | Verdict | Evidence / status |
|---|---|---|---|
| Sign-in | `/signin` | **KEEP** | Shared auth package; no 2FA code surface (pinned by `login_no_2fa_test`). |
| Email verification | `/verify` | **KEEP** | Signup verification (M7). |
| Shell + overview | `/workshop`, `/workshop/overview` | **KEEP** | Dashboard counts via `WorkshopDashboardDtos`. |
| Tenant switching | (in shell) | **KEEP** | `tenant_switch.dart` calls `/auth/select-organisation` and `/auth/select-workshop`; pinned by `tenant_switch_test.dart` (200+ lines). Management-assigned only. |
| Jobs | `/workshop/jobs`, `new`, `:id`, `edit`, `review`, `publish`, `report` | **KEEP** | Full lifecycle: create → assign → review/reject → publish → report. Template version pinned at creation (`WorkshopJobAdminService.create:533-548`). |
| Staff | `/workshop/staff`, `new`, `:id` | **KEEP** | Roles, activation, transfers (M2-06 cockpit). |
| Templates | `/workshop/templates`, `new`, `:id`, `edit`, `versions/:versionId` | **KEEP** | Workshop-scoped templates, clone, draft/publish, preview. |
| Settings | `/workshop/settings` (+ billing, integrations) | **KEEP** | Billing screens (M3-06), API keys/webhooks (M5-02/03/04), branding (M4-06/07). |
| Notifications | `/workshop/notifications` | **KEEP** | Inbox with read state. |
| Onboarding | (feature) | **KEEP** | M7-03 wizard. |
| Unauthorized | `/unauthorized` | **KEEP** | Guard M1-01. |

## Assessment

Workshop Admin is the most complete operational surface in the product: a workshop admin can create jobs, manage staff, author templates, review and publish inspections, and read billing without platform intervention. Tenant switching is management-assigned via the server selection endpoints, satisfying "no independent switching".

## Findings

| ID | Severity | Finding |
|---|---|---|
| WA-01 | P2 | Branch switching is available to workshop admins but the technician app has no switch by design (technicians stay bound). Verify in runtime that a transferred technician's old branch session is invalidated (FLOW 11) — code path exists, runtime unverified. |
| WA-02 | P3 | `Home`/`overview` duplicate concepts (shell landing vs dashboard); check for drift at runtime. |

## Not verifiable here

Rendered layouts, responsive behaviour, form validation UX, and the review/publish dialogs are BLOCKED without a running stack; no screenshot evidence could be captured in this session.
