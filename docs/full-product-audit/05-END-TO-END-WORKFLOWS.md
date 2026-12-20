# 05 — End-to-End Workflows

*Phase D · HEAD `d844a814` · **All 14 flows are BLOCKED in this environment** (no Docker/MySQL, no booted backend, no running apps, no browser target). Nothing below is claimed to pass. Code paths were mapped statically so a future session can execute them quickly.*

Status legend: **BLOCKED** (environment) · CODE-PATH MAPPED (entry points exist) · UNTESTED.

| Flow | Status | Code-path evidence | What must be executed to verify |
|---|---|---|---|
| 01 Enterprise onboarding (org → plan → workshop → branch → admin → technician) | BLOCKED, CODE-PATH MAPPED | `/api/v1/auth/signup*` (M7-01), platform org/workshop controllers, staff endpoints | Signup wizard, plan seed, branch create, admin create, technician invite on a live DB |
| 02 Master Library configuration (option → category → item → fields → bands → evidence → translation → publish) | BLOCKED, CODE-PATH MAPPED | `/platform/master/**`, translation desk, publish gates | Full authoring round-trip incl. translation gate refusal |
| 03 Template authoring → publish → availability | BLOCKED, CODE-PATH MAPPED | `/platform/master/templates/**`, `/workshop/templates/**` | Maker-checker approve and workshop availability |
| 04 Workshop-created inspection → report | BLOCKED, CODE-PATH MAPPED | `WorkshopJobAdminService.create`, technician endpoints, review/publish, report generation | Whole FLOW 04 with evidence |
| 05 Technician self-created inspection | BLOCKED, CODE-PATH MAPPED | `/jobs/new` route, JC endpoints (`TechnicianInspectionController`) | Create → inspect → submit → review |
| 06 Fully offline inspection + restart + sync | BLOCKED, CODE-PATH MAPPED | `offline/sync_service.dart`, `offline_store.dart`, Drift store | Network cut, crash/restart, reconnect, drain, verify zero loss |
| 07 Correction workflow (reject → fix → resubmit) | BLOCKED, CODE-PATH MAPPED | Review reject returns job to `IN_PROGRESS`; technician review endpoint | Reject selected findings and resubmit |
| 08 Content versioning (old job unchanged) | BLOCKED, CODE-PATH MAPPED | Job pins template version + item versions; report snapshots | Publish v2 and diff an old report byte-for-byte |
| 09 Document/report generation | BLOCKED, CODE-PATH MAPPED | `ReportGenerationService`, `PlatformJobDocumentService`, public link | PDF + public page consistency |
| 10 Organisation isolation | BLOCKED, CODE-PATH MAPPED | Org-scoped repositories + `requireOrgPermission`, neutral 404 patterns, isolation tests in suite | Two orgs, multi-branch, cross-tenant probes |
| 11 Technician transfer between branches | BLOCKED, CODE-PATH MAPPED | M2-06 cockpit; `TechnicianStore` job scoping | Transfer and verify old jobs/pending work/offline data |
| 12 Subscription lifecycle (activate → limits → renew → expire → suspend → restore) | BLOCKED, CODE-PATH MAPPED | billing package, `SuspensionSweep`, `DunningScheduler`, `EntitlementService` | Manual invoice + payment record (no live gateway) |
| 13 White-label experience | BLOCKED, CODE-PATH MAPPED | org branding endpoints, runtime theming, PDF/email branding (M4) | Brand an org and verify apps + report |
| 14 Localization matrix | BLOCKED (runtime), partially CODE-VERIFIED | Bundled en/ar/es/fr in all three apps (L2 done); RTL goldens exist | Switch each app to each language incl. RTL, report/PDF |

## Additional real-world workflows discovered that the plan does not name as flows

1. **Technician re-invitation / declined assignment** (decline requires reason; job returns to DRAFT/SCHEDULED/IN_PROGRESS) — verify no orphaned assignment rows.
2. **Public link revocation while a customer has the page open** (R-3 public report) — verify 410/404 behaviour and no cached-content leak.
3. **Subscription suspension while a technician is offline** — the technician keeps working locally; sync after reactivation must reconcile. No flow covers it.
4. **Template retirement while jobs are open on it** (pinned versions keep working) — verify in-progress jobs still load.
5. **Worker lease expiry mid-translation/report** (M6-05) — verify another instance resumes without duplicate rows.
6. **Data export request during active subscription** (M6-09) and **org deletion** with historical jobs (snapshots must retain labels).

## Evidence

None captured: no runtime was available. When resumed, run flows against a disposable MySQL container (Testcontainers path already exists in CI) and attach Playwright traces/screens to `evidence/`.
