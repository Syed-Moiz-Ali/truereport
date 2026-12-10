Status: DRAFT, last updated 2026-12-10

# PART 3B — Pre-mortem

Method: assume M1–M4 implementation goes badly; work backwards from each
failure to code evidence and a mitigation owned by a module. Founder
decisions of 2026-12-10 are applied throughout (suspension semantics,
upload limits).

## Resolved by reading this pass (X-G3 / X-G4 / X-G1)

- **X-G3 RESOLVED — decline target status:** `TechnicianInspectionService.java:519-528`:
  decline writes history to `IN_PROGRESS` if `startedAt != null`, else `DRAFT`
  (no schedule) or `SCHEDULED`; assignmentStatus becomes DECLINED (`:517,535`);
  declined job no longer readable by that technician (`:543-545`). Quirk: a
  declined-but-started job shows IN_PROGRESS with a DECLINED assignment.
- **X-G4 RESOLVED — acknowledge does not change status:** `acknowledge` requires
  status APPROVED or PUBLISHED (`WorkshopJobAdminService.java:1316-1318`), stamps
  `acknowledgedAt/By` (`:1322`), history row is status→same status (`:1324-1329`),
  idempotent when already acknowledged (`:1321`). `close` additionally requires
  `acknowledgedAt != null` (`:1346-1348`) then sets CLOSED (`:1354`).
- **X-G1 RESOLVED+DECIDED:** evidence uploads are raw octet-stream PUTs
  (`TechnicianInspectionController.java:171-177`, `VehiclePhotoController.java:51-56`),
  so prod multipart limits (`application-prod.yml:9-10`, 10MB/12MB) do not govern
  them; no explicit server cap for octet bodies was found in config (grep). Founder
  decision (00-decisions #10): multipart 50MB/55MB, octet cap 50MB, client caps
  unchanged, proxy ≥50MB pre-pilot checklist. Tunnel 16MB is dev-only
  (`evidence_validation.dart:70-72`).

## 1. One-workshop-per-user/token assumptions (the systemic risk)

| Assumption site | Evidence | Breaks when |
|---|---|---|
| JWT single `wid`+role | `JwtService.java:29-42` | Any multi-branch user; org-scope calls have nowhere to put `oid` |
| Primary-membership token resolution (+ unordered fallback) | `AuthService.java:365-374` | User with 2 branch memberships, no switch possible (B-G12) |
| `CurrentUser` single `workshopId`; all services take it | `CurrentUser.java:5`; e.g. `WorkshopJobAdminService` methods | Org dashboard/cross-branch reads impossible without CurrentUser v2 (B-G2) |
| Client `Session.workshopId = memberships.first` vs role = max | `session.dart:18-41` | Header branch ≠ token branch (W-G3) |
| `memberships.first` display name ×3 | `workshop_admin_home.dart:82-84`, `workshop_settings_page.dart:28-29`, `profile_page.dart:27-30` | Multi-branch users see arbitrary branch name |
| Workshop router exact-match guard | `admin_router.dart:63,89` | ORG_* roles → /unauthorized (W-G2) |
| Technician router exact-match guard | `technician_router.dart:48` | Tech+admin users locked out (T-G2) |
| Platform router no guard | `platform_router.dart:262-266` | Anyone sees platform UI (P-G1) |
| Storage keys job-scoped, no org prefix | `VehiclePhotoService.java:88`; evidence keys (2e §3) | Org export/delete can't prefix-wipe; meter-by-prefix impossible |
| Single `PUBLIC_BASE_URL` | `DeliveryService.java:342`, `WorkshopJobAdminService.java:2116`, `PublicBaseUrlGuard.java:18-23` | Per-org subdomains/custom domains (M4) |
| Notifications per-workshop rows | `platform_notifications` (V105, earlier audit) | Org-level notices (plan/suspend) have no home |

## 2. Caches / local DBs that leak or go stale on a switch

| Store | Tenant-scoped today? | Switch failure mode |
|---|---|---|
| Secure storage session (single key) | n/a (epoch-guarded) | Safe *if* switch overwrites atomically; in-flight restore could resurrect old branch (epoch guard `auth_repository.dart:43-49` mitigates) |
| ApiClient in-memory access token | token only | Old token used until refresh swap — switch must swap token *before* invalidating providers |
| Riverpod unkeyed providers (staff, templates, notifications, dashboard, counts) | **No** (W-G5) | Previous branch's staff/jobs/notifications flash or persist after switch |
| Shell-watched `notificationsProvider` | **No**, app-lifetime | Badge/leak across switch by construction |
| Workshop router closure state `lastPath/lastJobsQuery` | **No** (`admin_router.dart:40-41,72-86`) | Jobs query of branch A reapplies in branch B |
| Technician Drift DB | **No workshop/user columns; survives sign-out** (T-G1) | Branch A's queue replays against B; next user inherits evidence |
| SharedPreferences UI-message cache | Language-only (tenant-agnostic) | Low risk; bundles are global catalogs |
| Reference taxonomy store | In-memory (workshop/platform) / SharedPrefs (technician) | Global taxonomy — low risk, but stale after platform publishes changes |
| Platform hierarchy/overview providers | Platform-global (correct there) | n/a |

Mitigation (M1): tenant-keyed providers `(oid,wid)` in family keys + explicit
switch protocol (swap token → invalidate tenant providers → re-home route →
verify no old-branch keys cached). AutoDispose alone is **not** sufficient for
shell-watched providers.

## 3. Hardcoded role checks (server + client)

- Server: URL matchers (`SecurityConfig.java:98-100`) + ~30 `@PreAuthorize`
  sites (Part 2d matrix) + `isPlatformAdmin()` branches in 11 files + role
  strings in reference taxonomy (`ReferenceEnums` duplicates, earlier audit).
  Adding ORG_* roles without touching matchers = new endpoints unreachable or
  overexposed. Mitigation: M1/M2 permission model (B-G1/B-G3) — single source.
- Client: 3-value `Role` enum (`role.dart:1-4`); `fromApi` unknown→technician
  (`:10-25`); `isAdmin` getter (`:27`); `TemplateScope.fromJson` unknown→**platform**
  (`template_contracts.dart:10-14`, E-02 — privilege-direction bug); session
  privilege ladder (`session.dart:34-38`). Any new server role string silently
  degrades on old clients — server must therefore never *require* clients to
  understand new roles for existing flows (additive claim strategy, §5).

## 4. Deep links, public URLs, QR, email links

- Single global base: every public link is `publicBaseUrl + "/r/" + token`
  (`DeliveryService.java:342`, `WorkshopJobAdminService.java:2116`); guard
  requires one configured origin (`PublicBaseUrlGuard.java:18-23`). QR codes
  encode that same URL (`PlatformQrService.java:25` encodes caller-supplied
  content — content built from the same base, 2e §3). Printed/photographed QRs
  and emailed links in the wild embed the *old* host forever.
- Mitigation (M4): links minted per-org subdomain must keep resolving on the
  legacy host (redirect or dual-resolve by token) indefinitely; never break
  existing tokens. Suspension decision (#9) keeps reads working — host
  migration must preserve that.
- Technician deep links: web path strategy (`main.dart:21`); item codes are
  URI-encoded in routes (invariants — verified earlier). Org subdomain changes
  host only; paths unchanged → bookmarks survive if host redirects.
- Email: delivery mail + future password-reset mail link to `PUBLIC_BASE_URL`
  (M0 spec) — reset links minted pre-migration must not strand users (30-min
  TTL makes this low-risk; delivery links are the long-lived ones).

## 5. Mobile apps already in the field

No-prod-data decision means installed builds are dev/test devices, but the
compat rules still bind (pilot devices):
- **JWT:** new claims (`oid`, `scope`) are ignored by old verifiers/clients — safe. *Removing* `wid` from workshop tokens would break old clients + `CurrentUserService:59` (wid required for non-platform) — keep wid always present for branch sessions.
- **Login DTO:** old `Membership.fromJson` hard-casts `workshopId/workshopName/role as String` (`membership.dart:15-17`) — renaming/retyping any of those crashes old apps. Additive fields only.
- **New login steps:** select-org/branch must be skippable for single-branch users (auto-select), else old-flow users stall. Server-driven: if user has 1 org + 1 branch, token issuance is unchanged.
- **New 429s:** M0-07 auth limiter introduces 429 where old clients expect 401/400 — old UI shows generic error (acceptable, documented compat note in M0 §F).
- **Role degradation:** old workshop app + new ORG_* token → `/unauthorized` (W-G2) — rollout order: client (domain v2 + guards) before server issues ORG_* tokens to users of old builds; with no prod users this is a pilot-device wipe/reinstall note.

## 6. Test / golden churn and CI blind spots

- 496 tracked golden/screenshot PNGs under `client/**/test/**` (counted this pass via `git ls-files`). Branding (M4), shell/nav (M1/M2), guard and selector screens churn large parts of this set — budget re-baselining per module, never bulk-accept.
- CI today: Java `-DskipTests` (`.github/workflows/ci.yml:49`, `Dockerfile:7`), Flutter tests for technician only (`:34-35`) — workshop/platform regressions are invisible until M0-09 lands. **Do not start M1 client refactors before M0-09** (precondition in Part 5).
- Router guard tests exist for technician (pure function, `technician_redirect` @visibleForTesting `:36`); workshop/platform guards are inline closures — M1 guard work should extract pure functions the same way to keep tests cheap.

## 7. M0 conflicts with the org model

- **Password-reset tokens are user-global** (M0 §D) — correct pre/post org (identity is global), but reset *mail* branding/links become org-branded in M4 (link host = org subdomain when user has exactly one org; ambiguous for multi-org users — specify in M4: use `PUBLIC_BASE_URL` legacy host for reset links).
- **Rate limiter IP-keying** (M0-07) is tenant-agnostic — fine; org-aware abuse (one org credential-stuffing) needs the per-account lockout (exists) + M6 monitoring.
- **Timezone fix (M0-05)** persists branch timezone — compatible with M1 org default (branch overrides org). Backfill must copy *stored* values (update path was broken, so stored = creation default for many rows — Q01 row-count check will tell).
- **TOTP removal** eliminates the planned M0<->M1 sequencing conflict entirely (no enrol UI needed). Dormant server code must not be "cleaned up" mid-M1 (churn risk).
- **Hermetic CI (M0-09)** is a hard prerequisite for M1's tenant-isolation tests; flyway Java-migration discovery (Q27) must be proven there first.

## 8. i18n / RTL

- New org/billing/brand keys × 3 client catalogs × 5 languages via the translation desk (platform app) — lead time must be scheduled *before* M3/M4 UI freezes; missing keys render **empty strings** today (T-G5) which in billing screens reads as broken pricing.
- RTL: switcher/dashboard/billing layouts must mirror (existing `UiDirectionality` app-wide); dashboard charts/comparison tables are the highest-risk RTL surfaces (numbers/dates direction).
- Date locales: init from manifest (T-G6/P-G5) — org screens show dates in all five locales; test ar (RTL + numerals) explicitly.

## 9. Cross-branch query performance

- Org aggregates (dashboard, meters) start from `platform_jobs` scoped `workshop_id` (V105 FKs/PK verified; secondary index inventory **UNCLEAR** — grep showed PK/FK lines, index lines beyond first 15 not read). Without `(workshop_id, created_at, status)`-style indexes, org rollups scan per branch. M1 must add indexes for: jobs by org (via workshops join or denormalised org_id — Q23 decision point), seats (distinct user across memberships), storage (object inventory sum — `StorageMetrics` scheduled `:46` exists as pattern).
- Meter counting at request time (job-create) must be O(1)-ish: maintain counter rows updated transactionally at mutation points, not `COUNT(*)` scans — decide in M3 spec.
- Public-report rate limiter is in-memory per instance (`PublicReportRateLimitFilter.java:25` map) — multi-instance M6 must externalise or accept per-instance limits.

## 10. Backfill traps (workshop → org)

- **Slugs:** no slug column today; workshop names duplicate freely → generated slugs collide; need deterministic suffix + human review list. Slug immutability after first public link (Q47 proposal).
- **Duplicate emails:** `users.email_normalized` globally unique (`V1:31`) — backfill must *reuse* user rows for org memberships, never create shadow users. Two workshops where the same person is primary admin → same user becomes ORG_OWNER of one org and branch admin of other (per ADR-1 v2 rule) — intended but must be surfaced, not silent.
- **No primary admin:** workshops whose memberships lack `is_primary` fall back to unordered first (`AuthService.java:371`) — backfill owner choice must be explicit per such workshop (list them; Q01 counts).
- **Disabled workshops** (`workshops.status` CHECK ACTIVE/DISABLED, V1:13) → DISABLED orgs; their users get org-suspended experience in M3 (decision #9 semantics apply at org level).
- **Timezone values:** column has no CHECK (VARCHAR(64), `V1:8`-area) — invalid zone strings possible in seed data; backfill must validate via `ZoneId.of` and fall back to `Asia/Dubai` with a report.
- **Platform admins excluded** from org memberships (`platform_admin=true` users have wid=null by design).
- **Rollback:** expand-phase objects are droppable; after enforce (NOT NULL), rollback = restore backup taken at expand (no-prod-data assumed → seed rebuild acceptable, still verify Q01).

## 11. Other lead-engineer worries

- **Public token hygiene:** links are bearer tokens hashed at rest (good); QRs make them photographable — rotation exists (publish page) but printed QRs can't be recalled. M3 must not weaken this.
- **Chromium PDF generation** is a subprocess per document (earlier audit) — CPU/memory exhaustion under report bursts; queue depth alerting in M6.
- **LibreTranslate is a single point** for the whole i18n pipeline (internal compose service); org onboarding of a new language needs model downloads (compose comment) — ops runbook item.
- **Filesystem storage on one host** (decision #4): disk-full is the failure mode; `ProductionSafetyGuard` already requires persistent volume + min-free (`:39-57` area) — monitor `StorageMetrics`.
- **No push notifications:** org-level urgent notices (suspension) reach users only in-app/email — M3 dunning must use email, not in-app only.
- **Founder bus factor:** exactly one platform admin (owner) exists by design; last-admin guard (`HierarchyService.java:259`) prevents accidental lockout — keep through M2 sub-role work (count owners).
- **Evidence photos contain PII** (plates/documents): retention service exists but off by default in base config (earlier audit) — M3/M6 must set per-org retention defaults before pilot data.
- **Store review:** white-label claims in store listings + iOS plist findings (T-G8) can delay releases; verify early (M0-08 card).

## LOGIC GAPS (pre-mortem risks, new R-IDs)

| # | Risk | Evidence | Mitigation (owner) |
|---|---|---|---|
| R-1 | Switch leaks previous branch data via unkeyed providers + router closure state | §2 table | M1 switch protocol (W-G5) |
| R-2 | Old-client crashes from DTO shape changes (hard casts) | `membership.dart:15-17` | Additive-only DTO rule (M1) |
| R-3 | Printed QR/emailed links break on host migration | `DeliveryService.java:342`, `PlatformQrService.java:25` | Legacy-host dual resolution forever (M4) |
| R-4 | Org aggregate queries scan without indexes | §9 (index inventory UNCLEAR) | M1 index card + EXPLAIN checks in tests |
| R-5 | Backfill owner/slug/timezone surprises on seed data | §10 | M1 backfill report reviewed before enforce |
| R-6 | Golden churn hides real regressions during theming | 496 PNGs counted | M4: per-screen golden diff review, no bulk accept |
| R-7 | CI blind spots (Java skipped, 2 of 3 apps untested) hide M1 regressions | `ci.yml:34-35,49` | M0-09 precondition before M1 |
| R-8 | iOS camera crash/store rejection (missing plist strings) | T-G8 | M0-08 card (decided in M0 appendix) |
| R-9 | Meter counting via COUNT(*) scans slows job-create at scale | §9 | M3 counter-row design |
| R-10 | Suspended-org semantics leaking into public links (inconsistent reads during rollout) | Decision #9 | M3: single suspension check point in publish/create paths only |

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

New risk surfaces (design in `technician-job-creation.md`): one-workshop/token
assumptions extend to creation (token wid forced, assignee forced = caller);
offline-created jobs replaying after suspension must be rejected-but-retained,
never deleted; spam creation needs per-technician limiter (none exists today);
dependent offline ops must never sync against an uncreated local job (J-05);
admin fan-out notification must not leak cross-branch (branch admins only).
Register rows J-01..J-10 added to `issue-register.md`.
