Status: DRAFT, last updated 2026-12-10

# Issue Register (consolidated, Part 4 rewrite)

Supersedes the previous register. Sources: T-G1..T-G10 (technician), W-G1..W-G11
(workshop), P-G1..P-G10 (platform), B-G1..B-G13 (backend), X-G1..X-G5 (cross-cutting),
R-1..R-10 (pre-mortem), E-01..E-04 (extra verified findings). Task-card IDs M1+ are
proposed numbering until those module specs are written. "Before M1" = must be fixed
before M1 implementation starts (M0 items qualify by phase order; M1-first-card items
are marked explicitly).

| ID | Title | Severity | Evidence | Affects | Fix | Owner | Test | Task card | Blocks | Before M1? |
|---|---|---|---|---|---|---|---|---|---|
| T-G1 | Offline DB has no workshop_id/user_id; sign-out does not clear it | blocker | `offline_database.dart:26-114`; `auth_controller.dart:145-163` | technician, M1 | Schema v2 org/workshop/user columns; scope on switch, wipe on account change | M1 | Switch branch → other queue invisible; sign-out → DB empty; 2nd user sees nothing | M1-06 | M1 switch flow, pilot | **Yes** |
| E-02 | `TemplateScope.fromJson` unknown→platform (privilege-direction bug) | high | `template_contracts.dart:10-14` | workshop, platform, M1 | Domain v2: unknown→least privilege; add ORG value | M1 | fromJson('ORG') ≠ platform on new code; old-code behaviour documented | M1-01 | Org templates (M2) | **Yes** |
| W-G2 | ORG_* roles rejected: Role.fromApi degrade + exact-match guard | high | `role.dart:10-25`; `admin_router.dart:63,89` | workshop, M1 | Domain v2 six roles; scope+role predicate guards | M1 | ORG_OWNER reaches shell; TECHNICIAN still unauthorized in workshop app | M1-01 | All org screens | **Yes** |
| W-G3 | Session.workshopId (first) vs Session.role (max) mismatch; .first display names | high | `session.dart:18-41`; `workshop_admin_home.dart:82-84`; `workshop_settings_page.dart:28-29`; `profile_page.dart:27-30` | all apps, M1 | Single active-membership identity (oid,wid,role) everywhere | M1 | Multi-branch user: header==token wid==role branch on all screens | M1-01/M1-02 | Switcher, dashboards | **Yes** |
| W-G5 | Unkeyed providers leak stale branch data on switch; shell notifications app-lifetime | high | `admin_providers.dart:103-136`; `workshop_job_providers.dart:26-98`; `workshop_admin_home.dart:124-130` | workshop, M1 | Tenant-keyed (oid,wid) providers + switch invalidation protocol | M1 | Switch → no previous-branch staff/job/notification flash; keys contain wid | M1-04 | Branch switcher | **Yes** (design) |
| P-G1 | Platform router has NO role guard | high | `platform_router.dart:262-266` | platform, M1 | platformAdmin guard (first M1 card) | M1 | Workshop token in platform app → /unauthorized, no platform widgets | M1-01 | Org management screens | **Yes** |
| B-G2 | CurrentUser single workshopId blocks org reads | high | `CurrentUser.java:5`; `JwtService.java:42` | backend, M1 | CurrentUser v2 (oid, active wid, server-resolved branches/request) | M1 | Org-admin cross-branch GET ok; branch user cross-branch → 403/404 | M1-02 | Org dashboard, meters | **Yes** (is M1) |
| B-G12 | Token fallback unordered findFirst (nondeterministic branch) | high | `AuthService.java:369-371` | backend, M1 | Explicit active-workshop selection (JWT v2) | M1 | No-primary user: token wid always equals selection | M1-02 | Select flow | **Yes** |
| X-G1 | Upload limits mismatch: prod multipart 10MB vs client 15/20MB; octet PUTs uncapped in config | high | `application-prod.yml:9-10`; `evidence_validation.dart:69-73`; `TechnicianInspectionController.java:171-177` | backend, technician, M1 | Founder values: multipart 50MB/55MB, octet cap 50MB, client caps unchanged; proxy ≥50MB pre-pilot | M1 | 15MB video + 20MB photo upload via prod profile succeeds; >50MB rejected cleanly | M1-08 | **Pilot (must-fix before pilot)** | No (before pilot) |
| E-03 | Rate-limit filter trusts first X-Forwarded-For (spoofable) | high | `PublicReportRateLimitFilter.java:58,62` | backend, M0 | M0-07 keys on remoteAddr by default; XFF only behind known proxy hops | M0 | Spoofed XFF rotation does not reset limit | M0-07 | Auth hardening | **Yes** (M0) |
| E-04 | ProductionSafetyGuard secret tests — **CLOSED 2026-12-15 by M0-03** (was: no guard test exists) | medium | Test file existed since FULLTEST F2 (`shared/config/ProductionSafetyGuardTest.java`); M0-03 extended it 4→6 tests | backend, M0 | DONE: prod placeholder/blank webhook secret fails fast; valid passes; dev bypasses; NO TOTP check (per NO-2FA) | M0 | `prodWebhookSecretMustBePresentAndNotPlaceholder`, `prodValidConfigNeedsNoTotpFlag` pass; prod boot proof logged in PROGRESS M0-03 | M0-03 | M0 config safety | **Yes** (M0) |
| T-G10 | Release guard unwired; technician cleartext on | medium | `app_env.dart:79`; `AndroidManifest.xml:8` | technician, M0 | Wire assert in mains; https-only release config | M0 | Release build vs localhost backend crashes at startup | M0-08 | Pilot builds | **Yes** (M0) |
| T-G8 | iOS camera/photo plist strings absent from repo | medium | `Info.plist` grep empty (verification pass) | technician, M0 | Add NS* keys or prove injection via device build | M0 | iOS camera capture works on device; store review pass | M0-08 (new sub-card) | iOS pilot | **Yes** (M0 precedes M1) |
| B-G5 | Legacy jobs path wired end-to-end | medium | `WorkshopJobController.java:23-48`; `WorkshopJobService.java:33-34` | backend, M0/M2 | Freeze in M0-10; retire in M2 after traffic check (Q01/Q03) | M0→M2 | Legacy endpoint traffic = 0 logged before removal | M0-10, M2-05 | Schema truth completion | No |
| T-G2 | Max-privilege role locks tech+admin users out of technician app | medium | `session.dart:18-32`; `technician_router.dart:48` | technician, M1 | Guard on active membership role for this app | M1 | Tech+admin user opens technician app into tech branch | M1-01 | Multi-role users | No (M1) |
| T-G4 | SyncService retry has no backoff | medium | `sync_service.dart:52-69` | technician, M1 | Persisted nextAttemptAt + bounded exponential backoff | M1 | Failing op retries at increasing intervals, cap honoured | M1-06 | Offline robustness | No |
| T-G5 | Unresolved i18n key renders empty string | medium | `remote_english.dart:5-6` | all clients, M1 | Fallback to en bundle; CI catalog-completeness check | M1 | Missing key in test catalog → English shown, not blank | M1-09 | Org/billing screens | No |
| T-G6 | Date locales init en/ar only (tech); platform omits de | medium | tech `main.dart:16-19`; platform `main.dart:20-25` | technician, platform, M1 | Init from manifest languages | M1 | es/fr/de date pickers localised | M1-09 | Org screens dates | No |
| T-G7 | Cached jobs/checklist/evidence no TTL | medium | `technician_providers.dart:79-111` | technician, M1 | savedAt + TTL + freshness UI | M1 | Stale cache past TTL → refresh/error, not silent old data | M1-06 | Offline trust | No |
| W-G4 | Index-based shell selection breaks under menu filtering | medium | `workshop_admin_home.dart:134-135` | workshop, M1 | Id-based selection | M1 | Filtered menu (area mgr) selects correct section at every index | M1-05 | Role menus | No (M1) |
| W-G6 | AdminApi mixes platform+workshop+master surfaces | medium | `admin_api.dart:8-311` | workshop, M2 | Split interfaces per audience | M2 | Workshop binary cannot call platform endpoints (compile-time) | M2-04 | Clean boundaries | No |
| W-G9 | Publish consent gating duplicated client-side | medium | `job_publish_page.dart:471-484` | workshop, M2 | Server returns actions+readiness; client renders | M2 | Server consent-rule change reflected without client release | M2-03 | Publish correctness | No |
| W-G11 | No form-state survival in workshop app | medium | `admin_router.dart:74-86` only | workshop, M2 | Persist drafts keyed by tenant (optional) | M2 | Reload publish form → draft restored, same branch only | M2-04 | UX robustness | No |
| P-G3 | Per-screen PtShell wrapping (22 files) + dead PlatformShell | medium | PtShell grep count; `platform_shell.dart:23` zero consumers | platform, M1 | Router-level ShellRoute; delete dead shell | M1 | Every screen shelled incl. new org screens | M1-05 | Org screens consistency | No (M1) |
| P-G4 | Platform nav static const 5 | medium | `platform_nav.dart:56-87` | platform, M1 | Nav entries with visibility predicates | M1 | Org destination platform-only; id-based selection | M1-05 | Org entry point | No (M1) |
| P-G7 | Workshop creation non-atomic two calls | medium | `workshop_form.dart:239-251` | platform, M1 | Single atomic org+branch+owner endpoint | M1 | Failure injection mid-create → no orphan workshop | M1-07 | Onboarding (M7 uses same shape) | No (M1) |
| P-G8 | transferUser absent from platform client interface | medium | workshop `admin_api.dart:46` vs platform grep | platform, M2 | Reconcile to one hierarchy client | M2 | Platform UI transfers user between branches | M2-04 | Staff moves in chains | No |
| B-G1 | Platform authority one boolean (no owner/billing/support split) | high | `User.java:40-41`; `SecurityConfig.java:98-100`; 11 isPlatformAdmin files | backend, M2 | platform_role enum OWNER/BILLING/SUPPORT_RO; permission checks; last-owner guard | M2 | BILLING: billing 200/master writes 403; SUPPORT_RO: GET-only | M2-01 | M3 billing admin | No (M2) |
| B-G3 | Flat /platform/** URL space | medium | `SecurityConfig.java:98` | backend, M2 | `/platform/billing/**` + GET-only support matchers | M2 | Support token POST → 403 at matcher | M2-01 | B-G1 enforcement | No (M2) |
| B-G4 | Hybrid services dispatch legacy/clean inconsistently | high | `ReportService.java:129-141` vs `:215`; Task 3 rows 7/9/12 | backend, M2 | Split hybrids clean-first, then retire legacy branches | M2 | Admin+public paths return identical clean snapshot per job | M2-03 | Legacy retirement, branding (M4) | No |
| B-G8 | Workshop CRUD lives in localization module | medium | `localization/api/PlatformWorkshopController.java:26` | backend, M1 | Org+branch creation in tenancy/identity; deprecate localization writes | M1 | New org endpoint in tenancy; old path delegates | M1-07 | Module boundaries | No (M1) |
| B-G9 | Dual audit pipelines merged on read | medium | Task 3 row 2 (8 legacy-writer files) | backend, M2 | Single audit writer; org/billing events into it | M2 | One table answers platform audit; counts reconcile | M2-02 | Org audit trail | No |
| B-G10 | Job transitions: service checks vs taxonomy = two truths | medium | `WorkshopJobAdminService.java:625-1431`; reference transitions | backend, M2 | Service = enforcement; taxonomy = generated mirror (pick in M2 spec) | M2 | Generated diff between taxonomy and service = empty | M2-02 | Status vocabulary (X-G2) | No |
| B-G11 | No org/plan/usage/brand tables or endpoints | high | scoped grep empty (verification 1b) | backend, M1/M3/M4 | Build per module specs | M1/M3/M4 | Org CRUD + plan + brand endpoints live with tests | M1-03, M3-01, M4-01 | All enterprise features | No (is the plan) |
| B-G13 | Dev seeding checks isPlatformAdmin | low | `dev/DevDataInitializer.java:70` | backend, M2 | Seed via OWNER role | M2 | Dev seed works as OWNER, fails as BILLING | M2-01 | Dev workflow after split | No |
| X-G2 | COMPLETED terminal vocabulary ambiguity | medium | `queue_model.dart:98-105` vs `TechnicianInspectionService.java:720-723` | both, M2 | Freeze status vocabulary (M2 hygiene) | M2 | Single canonical status list; client buckets match server | M2-02 | Dashboards/counts | No |
| X-G3 | Decline target status — RESOLVED (IN_PROGRESS if started else DRAFT/SCHEDULED) | low | `TechnicianInspectionService.java:519-528` | technician, workshop | Document; keep quirk explicit in M2 vocabulary | M2 | Decline-started job shows IN_PROGRESS+DECLINED assignment in both apps | M2-02 | Status docs | No |
| X-G4 | Acknowledge target — RESOLVED (status unchanged, acknowledgedAt stamp) | low | `WorkshopJobAdminService.java:1313-1339` | workshop | Document in M2 vocabulary | M2 | Acknowledge then close sequence works; badge/state correct | M2-02 | Job close flow | No |
| X-G5 | Suspension semantics for public links | medium | Decision #9 (00-decisions) | backend, M3 | Links stay readable; block new publish/jobs/users only | M3 | Suspended org: old /r/ link 200, publish/create/invite 403 | M3-02 | Billing enforcement | No (decided) |
| R-1 | Switch leaks previous branch data (providers + router closure) | high | §2 pre-mortem table; `admin_router.dart:40-41` | workshop, M1 | Switch protocol incl. router-state reset | M1 | Switch → no prior-branch data/query anywhere | M1-04 | Switcher | **Yes** (design in M1-04) |
| R-2 | Old-client crashes from DTO shape changes | high | `membership.dart:15-17` hard casts | clients, M1 | Additive-only DTO rule + compat tests | M1 | Old session JSON parses on new client and vice versa | M1-01 | Rollout safety | **Yes** (rule before M1 coding) |
| R-3 | Printed QR/emailed links break on host migration | medium | `DeliveryService.java:342`; `PlatformQrService.java:25` | backend, M4 | Legacy-host dual resolution forever | M4 | Old-host link resolves after subdomain launch | M4-03 | White-label launch | No |
| R-4 | Org aggregate queries scan (index inventory incomplete) | medium | V105 grep PK/FK only in first 15 index lines | backend, M1 | Index card + EXPLAIN in tests (Q58) | M1 | Org dashboard query uses indexes (EXPLAIN attached) | M1-03 | Performance | No (M1) |
| R-5 | Backfill owner/slug/timezone surprises | medium | `AuthService.java:371`; V1 email unique; timezone no CHECK | backend, M1 | Backfill report reviewed pre-enforce (Q01 counts) | M1 | Report lists ownerless/slug-collision/invalid-tz rows; none enforced blindly | M1-03 | Org migration | No (M1) |
| R-6 | Golden churn hides regressions (496 PNGs) | medium | `git ls-files` count this pass | clients, M4 | Per-screen golden diff review, no bulk accept | M4 | Each golden change eyeballed vs spec | M4-02 | Theming rollout | No |
| R-7 | CI blind spots hide regressions (Java skipped; 2/3 apps untested) | high | `ci.yml:34-35,49` | all, M0 | M0-09 hermetic CI before M1 client work | M0 | CI red on seeded regression in any app/backend | M0-09 | Everything after | **Yes** (M0) |
| R-8 | iOS camera crash/store rejection | medium | T-G8 evidence | technician, M0 | Plist keys or injection proof (M0-08 sub-card) | M0 | Device camera capture works | M0-08 | iOS pilot | **Yes** (M0) |
| R-9 | Meter counting scans slow job-create | medium | pre-mortem §9 | backend, M3 | Counter rows updated transactionally at mutations | M3 | Job-create latency flat as history grows | M3-01 | Billing scale | No |
| R-10 | Suspension semantics inconsistent during rollout | medium | Decision #9 | backend, M3 | Single suspension check point (publish/create/invite only) | M3 | Suspended org test matrix passes per decision #9 | M3-02 | Billing lifecycle | No |
| E-01 | 12+ hardcoded TrueReport brand sites (expanded list) | medium | verification Step 1a grep list | all clients, M4 | Parameterise every site; hygiene allowlist → zero | M4 | Tenant-branded build: zero brand literals outside platform surfaces | M4-01/M4-02 | White-label | No |
| P-G5 | Platform boot locales omit de | low | `main.dart:20-25` | platform, M1 | Manifest-driven init (with T-G6) | M1 | de dates render in platform app | M1-09 | Locale completeness | No |
| P-G6 | No darkTheme/themeMode (platform) | low | `main.dart:52-62` | platform, M4 | Explicit light-only mode | M4 | OS dark mode → platform stays light, no half-dark widgets | M4-02 | Polish | No |
| P-G10 | Reference taxonomy in-memory only (platform) | low | no override in platform main | platform, M1 | Persisted store (with W-G8) | M1 | Cold start offline → taxonomy available | M1-10 | Offline starts | No |
| W-G7 | Notifications twin-key manual invalidation | low | `notifications_page.dart:94-108` | workshop, M1 | Single invalidation helper | M1 | Mark-read updates badge+list both filters | M1-04 | Switch hygiene | No |
| W-G8 | Reference taxonomy in-memory only (workshop) | low | `providers.dart:19-20`; no override | workshop, M1 | Persisted store | M1 | Reload → taxonomy cached | M1-10 | Offline starts | No |
| W-G10 | Settings plate assumes one workshop | low | `workshop_settings_page.dart:28-29` | workshop, M4 | Org/branch settings split | M4 | Settings shows org + active branch | M4-02 | Branding settings | No |
| B-G6 | Schedulers in-process, no multi-instance locking verified | medium | 5 @Scheduled sites (2d) | backend, M6 | DB claim/lease per worker before >1 instance | M6 | 2 instances → each job once | M6-01 | Scale-out | No |
| B-G7 | SMS/WhatsApp channels advertised, Fake provider only | medium | Task 3 row 13 | backend, M5 | Real providers or plan-gated visibility | M5 | SMS via real provider, webhook dedupe intact | M5-03 | Delivery promises | No |

## Superseded (kept for traceability — do not implement)

| ID | Title | Was | Superseded by |
|---|---|---|---|
| W-G1 | Workshop login cannot complete 2FA challenge → lockout risk on flag flip | blocker (temporarily) | NO-2FA decision 2026-12-10: challenge→error-only is permanent accepted behaviour; no verify UI |
| P-G2 | No TOTP enrol/recovery UI anywhere | blocker (temporarily) | NO-2FA decision: enrolment UI will not be built; server TOTP dormant (flag off) |
| S-01 | M0 rule G7 "forced to enrol at login" + M0-08 TOTP scope + `ADMIN_TOTP_REQUIRED` flip + TOTP guard test | M0 spec items | Removed by NO-2FA decision; guard tests kept only for placeholder secrets (E-04) |

## Truly unknown cells (listed separately, per instructions)

- Final M1–M7 task-card numbering: assigned when each module spec is written (IDs above are proposed).
- B-G4 `setPdfDownload` clean-branch existence (full method not read) — M2 discovery.
- Guard-test file path for E-04: new file, path chosen by implementer under `shared/config` tests.
- Q58 index inventory, Q59 rate-limit window: see `open-questions.md` (who must answer named there).

## Added 2026-12-10 — Technician job creation (J-01..J-10)

Design source: `technician-job-creation.md`. Founder defaults D-J1..D-J5 recorded there.

| ID | Title | Severity | Evidence | Affects | Fix | Owner | Test | Task card | Blocks | Before M1? |
|---|---|---|---|---|---|---|---|---|---|---|
| J-01 | No technician job-creation path exists (feature gap vs founder requirement) | high | Routes `TechnicianInspectionController.java:56-213` (no create); client api has no create; e2e uses workshop route `tools/e2e_create_job.js:34` | technician, backend, M1 | Shared creation core + `POST /technician/jobs` + self-service template list | M1 | Tech creates job → board → complete → PENDING_REVIEW E2E | JC-01, JC-02, JC-03 | Technician self-service | No (is M1 work) |
| J-02 | Assignment init knows only INVITED/REVOKED; self-created needs ACCEPTED | high | `PlatformJobStore.java:693-698`; complete gate `TechnicianInspectionService.java:635` | backend, M1 | ACCEPTED init path for technician-created jobs | M1 | Self-created job completable without accept call | JC-02 | Technician flow | No (M1) |
| J-03 | Creation logic locked behind WORKSHOP_ADMIN guard (`requireWorkshop`) | medium | `WorkshopJobAdminService.java:1673-1678`, create `:522-618` | backend, M1 | Extract shared creation service; per-actor forcing (wid+assignee=caller) | M1 | Payload assignee spoof → 400; cross-branch template → 404 | JC-01 | Both create paths | No (M1) |
| J-04 | Offline checklist: snapshot is server-lazy; offline new jobs have no items cached | high | Lazy insert `TechnicianInspectionService.java:1036`; picker must cache template detail | technician, M1 | Cache self-service template checklists at picker time; pin at replay by templateVersionId | M1 | Offline create → offline checklist work → sync pins correct version | JC-05, JC-06 | Offline creation | No (M1) |
| J-05 | Dependent offline ops must not sync against uncreated local jobs | medium | Replay switch `sync_service.dart:74-84`; ORDER BY created_at `offline_store.dart:545` | technician, M1 | `job_create` op first; id mapping local→server; held ops on REJECTED | M1 | Create fails server-side → dependents held local, evidence retained, retry works | JC-05 | Offline sync integrity | No (M1) |
| J-06 | Meter/suspension semantics for offline-created jobs undefined | medium | Decision #9 (00-decisions); M3 meters planned | backend, M3 | Over-limit replay accepted+flagged; suspended replay rejected-but-retained (Q63 founder confirm) | M3 | Over-limit: offline job syncs, next online create blocked; suspended: retained then syncs post-reactivation | JC-08 | Billing enforcement | No |
| J-07 | No admin notification fan-out on technician-create | medium | notify() targets technician only `WorkshopJobAdminService.java:607-608` | backend, workshop, M2 | Notify branch admins on JOB_CREATED_BY_TECHNICIAN | M2 | Admin inbox shows tech-created job event; other branch admins do not | JC-07 | Admin visibility | No |
| J-08 | Consent capture for technician-created jobs unspecified | medium | `consentGranted` admin field `WorkshopJobAdminService.java:553` | technician, M1 | Same field on device form (Q64 founder confirm) | M1 | Consent value persists; publish gate unchanged | JC-06 | Publish flow | No |
| J-09 | No create-rate abuse limit for technician creation | medium | No limiter on create today (M0-07 covers auth only) | backend, M3 | Per-technician create meter/limiter (Q65 value in M3) | M3 | Burst creates blocked at limit with clean error | JC-08 | Abuse resistance | No |
| J-10 | Source column backfill assumes all existing jobs ADMIN | low | No tech create exists (§1a); re-verify Q01 counts | backend, M1 | Expand→backfill 'ADMIN'→enforce CHECK | M1 | Row-count check pre-enforce; source defaults ADMIN | JC-01 | Source badge/filtering | No |

## Closures appended 2026-12-10 (founder confirmations)

- **J-08 CLOSED:** consent captured in technician New job form as REQUIRED toggle
  (server-enforced for technician creates), visible to admin on review. Owner JC-06/JC-02.
- **J-09 CLOSED (design):** per-user job-create rate limit default 20/hour,
  configurable — added to JC-02 scope; M3 JC-08 meter notes separate. Q65 closed.
- **Q63 CLOSED:** suspended-org offline replay = rejected-but-retained, syncs after
  reactivation (confirmed). **Q64 CLOSED** by consent confirmation above.
