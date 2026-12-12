Status: DRAFT, last updated 2026-12-10

# PART 1 — CURRENT UI AUDIT (verified)

## 1.1 Route trees (GoRouter)

All three apps share the same skeleton: `GoRouter` created **once** per app, an `_AuthRefresh` listenable re-runs `redirect` on auth change (`technician_router.dart:28-31`, `admin_router.dart:31-34`, platform equivalent `platform_router.dart:28`), explicit 404 `errorBuilder`, `initialLocation: '/signin'`.

### workshop_admin_app — `client/apps/workshop_admin_app/lib/src/admin_router.dart`

Guard (`:48-90`): no session → `/signin`; session with `role == Role.workshopAdmin` → allowed, `/signin|/|/workshop` → `/workshop/overview` (`:63-71`), jobs query params preserved across detail navigation (`:74-86`); **any other role → `/unauthorized`** (`:89`) — note a `platformAdmin` session is *rejected* here.

| Path | Screen (builder/import evidence) | Notes |
|---|---|---|
| `/signin` | `WorkshopLoginPage` (`:93-95`) | |
| `/workshop` | redirect → overview (`:96-99`) | |
| `/workshop/overview` | `OverviewPage` (`:104-107`) | inside ShellRoute (`:100-102`) |
| `/workshop/jobs` (+`new`, `:id`, `:id/edit`, `:id/review`, `:id/publish`, `:id/report`) | Jobs tab + setup/record/review/publish/report pages (imports `:10-17`) | exact builder per sub-route **UNCLEAR** (not all builder lines read) |
| `/workshop/staff` (+`new`, `:id`) | `StaffTab`, create form, dossier (`:19-21`) | |
| `/workshop/templates` (+`new`, `:id`, `:id/edit`, `:id/versions/:versionId`) | `TemplatesTab`, builder, version view (`:22-24`) | |
| `/workshop/settings` | `WorkshopSettingsPage` (`:249-250`) | |
| `/workshop/notifications` | `NotificationsPage` (`:253-254`) | routed but **not** a shell destination (§1.2) |
| `/unauthorized`, 404 | inline pages (`:259-260`, `:47`) | |

### platform_admin_app — `client/apps/platform_admin_app/lib/src/platform_router.dart`

Guard (`:252-276`): no session → `/signin`; **any non-null session passes — no role check at all** (`:262-266`, only exception: transitions flag, §1.4). Routes are flat `GoRoute`s in `_buildRoutes()` (`:277`), no ShellRoute in router (shell is applied per-screen — **UNCLEAR** exact wrapping point).

| Path group | Screens/routes |
|---|---|
| `/`→`/dashboard` (`:53`), `/signin` (`:54`), `/dashboard` (`:58`) | |
| `/workshops` (`:63`) + `new` (`:73`), `:id` (`:93`), `:id/edit` (`:87`), legacy redirects `add-staff`/`register`/`details` (`:77-85`) | workshop list/record/form |
| `/checklist`→`/checklist/items` (`:101-103`), `items/new`, `items/:id/edit` (`:110-115`), `/checklist/categories` (`:123`), `/checklist/option-sets` (`:128`), `/checklist/templates` + `:id` (`:135-144`), `/checklist/health` (`:152`) | master library |
| `/configuration/*` (`:158-179`): statuses/enums/dropdowns redirect to option-sets; **`/configuration/transitions` gated** (§1.4); `/configuration/translations` | |
| `/reports`→`/reports/document-types` (`:185-187`) | |
| `/profile` (`:190`), `/profile/languages` (`:194`), `/settings*` legacy redirects (`:200-203`), `/audit-log` (`:205`) | |
| Legacy redirects (`:210-238`): `/master-library*`, `/config-health`, `/document-types`, `/languages`, `/data-catalogues`, `/equipment` | |

### technician_app — `client/apps/technician_app/lib/src/technician_router.dart`

Guard is a pure, testable function `technicianRedirect` (`:37-52`): loading→null; no session→`/signin`; `role != Role.technician`→`/unauthorized` (`:48-50`); signed-in on `/signin`→`/jobs`.

| Path | Screen |
|---|---|
| `/signin` (`:76-79`) | `TechnicianSignInPage` |
| ShellRoute (`:82`): `/jobs` (`:87-88`), `/profile` (`:91-92`) | two-tab shell (§1.2), IndexedStack |
| `/sync` (`:97-98`), `/inbox` (`:101-102`), `/sync/conflicts/:id` (`:105-106`) | top-level, outside shell |
| `/jobs/:id` (`:110-111`), `/jobs/:id/items/:itemCode` (`:115-116`), `/jobs/:id/summary` (`:155-156`), `/jobs/:id/signature` (`:160-161`), `/jobs/:id/completed` (`:165-166`) | inspection flow |
| `/unauthorized` (`:170`), 404 (`:62-63`) | |

## 1.2 Shells, navigation, responsive behaviour

**Workshop admin** — `WorkshopAdminShell` (`features/home/workshop_admin_home.dart:57-141`) inside `ShellRoute` (`admin_router.dart:100-102`):
- Destinations are an **unconditional fixed list of 5** built in `build()` (`workshop_admin_home.dart:90-121`): Overview, Jobs, Staff, Templates, Settings. The `WorkshopSection` enum (`:21-26`) + `location` getter (`:34`) doubles as route definition; `selectedIndex` is derived from location (`:134-135`). Notifications is a route but deliberately not a destination (`fromLocation` returns null for it, `:43-44`).
- Layout (`ui/ws_shell.dart:27-29,73-76`): `>=1024` left identity rail (264px <1440, 288px ≥1440); `<1024` 56px identity strip + floating bottom dock. Breakpoints: `WsBreakpoints` phone=600, tablet=1024, wide=1440 (`ui/ws_tokens.dart:5-9`).

**Platform admin** — navigation data centralised in `PlatformNavData.primaryItems` (`components/platform_nav.dart:56-87`): exactly 5 entries — Dashboard, Workshops, Checklist, Reports, Settings/Profile (`isActive` logic `:19-47`); audit log lives inside Profile, not the dock (`:36-45,50-51`). Layout (`ui/pt_shell.dart:120-124`): `>=1024` rail (240px <1440, 264px ≥1440), else dock (`components/platform_shell.dart:88`, `shell/platform_dock.dart:46` reads the same `primaryItems`). Breakpoints identical values (`ui/pt_tokens.dart:6-10`: 600/1024/1440).

**Technician** — `TechnicianShell` (`features/shell/technician_shell.dart:13`): `IndexedStack` of Jobs/Profile (`:55`), middle Sync action pushes `/sync` with badge from `syncQueueStatusProvider` (`:22-42`), rendered as `PitRail` at larger widths / `PitDock` bottom bar (`:66-76`). Width logic via `PitTokens.bpMedium` (`ui/pit_board.dart:485`, `pit_surfaces.dart:433` — numeric value **UNCLEAR** this session).

⚠️ **Two breakpoint systems coexist**: app-local 600/1024/1440 (above) vs design_system's own (`components/admin_chrome.dart:382,422` ≥900 sidebar; `shell_dock.dart:36` ≥680) — which wins per screen is **UNCLEAR** and matters for Part 4.

## 1.3 Session, role, workshop in state

- **Domain model** (`client/packages/domain/lib/src/`): `Session{accessToken, refreshToken, user, memberships}` (`session.dart:5-16`); `Role{technician, workshopAdmin, platformAdmin}` (`role.dart:1`, privilege map `session.dart:34-38`).
- **⚠️ Key inconsistency found:** `Session.role` = *highest-privilege* membership (`session.dart:18-32`, comment explains why), but `Session.workshopId` = **`memberships.first.workshopId`** (`session.dart:40-41`). Role and workshop can come from *different* memberships. The API contract promises no membership order (comment `:22-24`).
- **Auth state:** single shared `authControllerProvider` (`packages/auth/lib/src/auth_controller.dart:46,50`), an `AsyncNotifier<Session?>`; restore = secure-storage token → `GET /auth/me` (`auth_repository.dart:28-29,51-115`), non-401 failure keeps cached session (offline-friendly), 401-after-refresh clears. Persistence: `SecureSessionStore`, key `truereport.session` (`session_store.dart:13-17`).
- **Membership list usage today — only `.first`:** workshop display name in shell (`workshop_admin_home.dart:82-84`) and settings (`features/settings/workshop_settings_page.dart:28-29`); technician profile workshop name (`features/profile/profile_page.dart:27-30`). No screen iterates memberships, none switches.
- **Per-app Riverpod surface** (examples, verified names): workshop — `adminApiProvider`, `hierarchyProvider`, `staffProvider`, `templatesProvider` (`admin_providers.dart:7-135`), `cleanJobsProvider.family`, `notificationsProvider` (`workshop_job_providers.dart:26-98`); technician — `offlineStoreProvider`/`DriftOfflineStore`, `connectivityProvider`, `syncServiceProvider`, job/checklist families (`technician_providers.dart:38-236`); platform — `platformApiProvider`, `platformConfigApiProvider`, `hierarchyStateProvider` (`platform_providers.dart:14-100`). All are plain `FutureProvider`s — **no provider keys on workshop/org today** (families key on job/template ids only).
- Technician offline DB (`offline/offline_database.dart:26-111`): tables `local_store, sync_operations, evidence_blobs, guide_blobs, dynamic_assessments, sync_conflicts` — grep for “workshop” in `offline_database.dart`/`offline_store.dart` returned **zero hits**: the offline store has **no workshop scoping column** (verified negative).

## 1.4 Switcher, role-filtered menus, feature flags

- **Workshop/organisation switcher: NOT FOUND.** Grep across `client/**/lib` for switch/select-workshop/organisation/activeWorkshop found only false positives (`dashActiveWorkshops` i18n keys). There is no switch UI, no select endpoint call, no org concept in any client (consistent with §1.3).
- **Role-based menu filtering: NOT FOUND.** Workshop destinations are a fixed unconditional list (`workshop_admin_home.dart:90-121`); platform destinations are a `static const` list (`platform_nav.dart:56-87`); technician tabs fixed. Nothing filters by `session.role`.
- **Feature flags:** (1) Platform transitions editor: `workflowEditingEnabledProvider` hardcoded `false` (`platform_features.dart:5`) + router redirect to `/profile` (`platform_router.dart:271-273`) — while `FEATURE_FLAGS.md:9,23,29` promises a `--dart-define` (stale doc, known issue). (2) Workshop: `adminShowcaseProvider` from `bool.fromEnvironment('ADMIN_FIGMA_SHOWCASE')` (`admin_providers.dart:38-47`); what it gates exactly **UNCLEAR** (provider read, consumers not traced).
- `packages/auth/lib/src/role_home.dart` (`RoleHomeScaffold`/`RoleHomeShell`, role→label switch `:85-87`) exists but has **zero usages** outside its own file (grep-verified) — dead shared widget.

## 1.5 Branding as it appears today

- **Web titles (static HTML):** `TrueReport Technician` / `TrueReport Workshop Admin` / `TrueReport Platform Admin` (`apps/*/web/index.html:32`); apple-mobile title `:26` (platform's is literally `platform_admin_app` — mismatch worth noting).
- **In-app wordmarks (hardcoded defaults):** `SigninMark.appName = 'TrueReport'` (`packages/auth/lib/src/signin/signin_mark.dart:14`), technician `PitWordmark` default `brand = 'TrueReport'` (`apps/technician_app/lib/src/ui/pit_brand.dart:37`), design-system `ShellIdentityStrip` literal `'TrueReport'` (`packages/design_system/.../shell/shell_identity_strip.dart:63`).
- **One dynamic-ish seam:** platform `platformAppTitleProvider` resolves the *l10n* title key with fallback (`platform_providers.dart:87-94`) — language-dynamic, **not** tenant-dynamic.
- **Name-only tenancy:** the only tenant identity rendered anywhere is workshop *name text* from `memberships.first.workshopName` (§1.3). No logo asset, no per-workshop colours, no favicon switching found — grep-scoped negative; exhaustive asset audit **UNCLEAR**.

## 1.6 Where role checks happen in UI

| Layer | Technician | Workshop | Platform |
|---|---|---|---|
| Router guard | ✓ strict (`technician_router.dart:48` `role != technician` → unauthorized) | ✓ strict (`admin_router.dart:63,89` exact `workshopAdmin` only) | ✗ **none** — any session passes (`platform_router.dart:262-266`) |
| Shell/menu | fixed tabs | fixed 5 destinations, unfiltered | fixed 5 items, unfiltered |
| Widget level | — | — | display-only role *label* switch (`platform_shell_sheets.dart:25-32`) |

Grep for `session.role`/`Role.*` across all three `lib/` trees returned only the hits above — no widget-level permission gating exists today (grep-scoped). Real enforcement is server-side (JWT role); client guards are UX routing only — which is precisely why platform app accepts any session today.

---

# PART 2 — FEASIBILITY VERDICT

## Requirement-by-requirement verdicts

| # | Requirement | Verdict | Effort | Risk |
|---|---|---|---|---|
| 1 | Sign-in → select organisation → select branch | **Needs refactor** | M | Medium |
| 2 | Branch switcher anytime from shell | **Needs refactor** | M | Medium |
| 3 | Role-based menus (4 roles, same app) | **Needs refactor** | M | Medium |
| 4 | Org dashboard, cross-branch comparison | **Fits existing app*** | M | Low–Med |
| 5 | Billing / plan / usage pages (owner/admin) | **Fits existing app*** | M | Low (UI) |
| 6 | Org branding settings + runtime theming | **Needs refactor** | L | Medium |
| 7 | Org template library (platform→org→workshop) | **Needs refactor** | M | Medium |
| 8 | Org users + invitations + area-manager branch assignment | **Fits existing app*** (new screens) | M–L | Medium |
| 9 | Platform: orgs → branches drill-down, plans, usage, suspend | **Fits existing app*** | M | Low (after guard fix) |
| 10 | Technician: 1-branch sign-in / multi-branch tech | **Fits (1 branch) / Needs refactor (multi)** | S / M–L | Medium–High (offline) |

\* “Fits” = new screens inside the existing shell; still presupposes the §1–§3 refactors (guards, session v2, menu filtering) land first.

**1. Select-org/branch flow — M, medium risk.** *Evidence:* session model has the role/workshop mismatch (gap 2); login already returns the full membership list (`auth_repository.dart` restore via `/auth/me`, `session.dart:47-49` parses it) but nothing consumes beyond `.first`; routers re-run redirect on auth change via `_AuthRefresh` (good seam, all 3 apps). *Must change:* `packages/domain` Session/Membership (org memberships, active oid/wid — Part 4), `packages/auth` select endpoints + repository, router guards gain “needs-selection” outcomes, two new screens per app that needs them (workshop + platform; technician only if multi-branch). *Risk:* auth-flow regression — the restore/refresh paths are subtle (401-clears-session logic, `auth_repository.dart:91-115`); mitigated by existing widget tests around session flow.

**2. Branch switcher in shell — M, medium.** *Evidence:* shell identity area already renders workshop name from `memberships.first` (`workshop_admin_home.dart:82-84`, `ws_shell.dart:27-29` identity strip/rail is the natural host); destinations are route-driven (`context.go`, `:67-70`) so a switch can re-home to the current section root. *Must change:* switcher widget in both rail and dock variants, `activeWorkshop` provider (Part 4), cache invalidation on switch (all current providers are unkeyed `FutureProvider`s — Part 4 is where the leak-proofing lives). *Risk:* stale cross-branch data flashing after switch if invalidation is missed — testable, but must be designed, not patched.

**3. Role-based menus — M, medium.** *Evidence:* workshop destinations are built unconditionally (`workshop_admin_home.dart:90-121`) **and selection is by enum index** (`selectedIndex: activeSection?.index`, `:134-135`, `onSelected` indexes `WorkshopSection.values`) — naïvely filtering the list corrupts selection mapping. Platform items are `static const` (`platform_nav.dart:56-87`). *Must change:* destination model gains a visibility predicate (role/scope), selection becomes id-based not index-based, guards use the same predicate source. *Risk:* index-mapping bug is the classic failure here; also gap 3 means ORG_* roles currently never even reach the shell.

**4. Org dashboard — fits (after 1+3), M, low–med.** *Evidence:* `OverviewPage` pattern exists in workshop shell (`workshop_admin_home.dart:224-234` section switch); platform dashboard sections exist (`dashboard_sections.dart`). Org dashboard is one more section/screen reading a new org-scoped endpoint. *Risk* is backend aggregation correctness, not UI fit.

**5. Billing/plan/usage — fits (after 1+3), M, low UI risk.** *Evidence:* settings page exists as the natural host (`workshop_settings_page.dart`, uses `memberships.first` today `:28-29`); limits/error states are new copy, not new patterns. *Must change:* menu visibility (owner/admin only, via §3 refactor), usage bars, over-limit/suspended states (Part 3).

**6. Branding + runtime theming — L, medium.** *Evidence:* hardest-coded surface in the audit — `signin_mark.dart:14`, `pit_brand.dart:37`, `shell_identity_strip.dart:63`, static web titles (`apps/*/web/index.html:32`), platform title is l10n-dynamic only (`platform_providers.dart:87-94`), 3 app palettes + generated tokens. *Must change:* brand profile fetch at startup (post-selection), theme construction becomes brand-parameterised in all 3 apps, web title/favicon set after org resolution. Largest single UI refactor; golden tests will churn (expected, budgeted in L).

**7. Org template library — M, medium.** *Evidence:* templates tab/builder already exist in workshop app (`templates_tab`, `template_builder_page` — router imports `admin_router.dart:22-24`); platform templates screen exists. *Must change:* domain `TemplateScope` gains ORG, scope badges/filters in both apps, org section in workshop templates. Server scope-rule changes are M1/M2 backend work.

**8. Org users/invitations/area assignment — fits as new screens, M–L, medium.** *Evidence:* staff management exists at branch level (`StaffTab`, dossier — `admin_router.dart:19-21`); org-level user list is the same screen pattern one level up; branch-assignment multi-select is a new widget but a standard one. *Risk:* permission-matrix mistakes (who can assign whom) — UI must mirror server rules exactly (Part 3 authz notes).

**9. Platform org management — fits (after guard fix), M, low.** *Evidence:* `/workshops` list + record + edit already exist (`platform_router.dart:63-93`); orgs list is a sibling section above it reusing the same table/record patterns. **But:** platform router performs *no* role check (`platform_router.dart:262-266`) — today the only “protection” is that nobody else is given the app. Adding org/plan/suspend screens there without a guard means a workshop-admin session opened in platform app sees full org-management UI (server still 403s the data — UX leak + support confusion). **Mandatory cheap fix in M1: `role == platformAdmin` guard + redirect test.** With that, risk is low.

**10. Technician — split verdict.** 1-branch tech: **fits as-is** (guard already exact, profile shows `.first` workshop — correct when there is one). Multi-branch tech: **needs refactor, M–L, medium–high risk**, driven by gap 4: the offline Drift store (`offline_database.dart:26-111`) has no workshop column, so pending ops/evidence from branch A would sync against branch B if a tech switches mid-queue. Decision in §5 below.

## Direct answers

**1. Firm recommendation: NO new app.** Org screens live in `workshop_admin_app` (ORG_OWNER/ORG_ADMIN/AREA_MANAGER are branch-app users: same jobs/templates/staff vocabulary, same shell, same packages); org management lives in `platform_admin_app`; technician app stays technician-only. Reasons, all evidence-based: shared `auth`/`domain`/`design_system`/`api_client` packages already serve all three apps (one session refactor benefits every app — a fourth app would fork that); router/shell patterns are data-driven lists that accept new destinations (§3 above is a refactor of *selection*, not architecture); the expensive parts (session v2, switch flow, theming) are unavoidable in *any* topology — a new app pays them **plus** a fourth shell/router/auth integration. The refactor estimate (mostly M per requirement) is materially cheaper than new-app bootstrap + parity.

**2. A separate “Organisation Portal” becomes the better choice only if one or more of these become true:**
- **Security separation is mandated** — e.g. regulators/enterprise contracts require org owners to authenticate via org SSO with different session policy than branch staff, and sharing a binary/auth flow with technician/workshop roles is unacceptable to customers. (Today's guard design forces this analysis in M1 anyway; the trigger is a *customer requirement*, not code.)
- **Per-chain branded store builds arrive** — white-label at the *store listing* level (own icon/name per chain) cannot be done with dynamic in-app branding; that decision was deferred, and if reversed, a portal *web* app per org subdomain still wouldn't need to be a separate *mobile* app.
- **Navigation outgrows the shell** — concrete threshold: org sections exceed ~3 new top-level destinations beyond the current 5, *and* reporting becomes a BI-style surface needing layouts the current shell/grid patterns can't serve (golden-test evidence would show this in M1/M2 implementation).
- **Different release cadence** — portal pages ship weekly for finance users while branch app releases monthly through store review.
- **Team grows past ~2 FE devs** working in parallel on org vs branch features, where merge/dot-conflict cost in one shell exceeds app-split cost.
- **Web-first divergence** — if org portal becomes a browser-only analytics product while workshop app must stay phone/tablet-first, splitting *web* deployment (same code repo, separate entrypoint) may beat in-app sections. Note: this is the cheapest form of separation and should be tried before a truly separate app.

**3. Is the current plan wrong? No — but it was understated.** The code supports in-app org screens; nothing found requires a fourth app. Honest corrections to the plan instead: (a) §1/§3 refactors (session v2, index-free menu selection, strict guards) are *prerequisites*, not optional polish — the saved plan's Phase 1/2 must name them explicitly; (b) requirements 6 and 10 are L-sized, not M — white-label and multi-branch technician are the schedule risks; (c) platform app's missing role guard is a real pre-existing hole that org screens would widen.

**4. Platform admin app:** Yes, org management belongs there (it is the only app whose router/shell already model platform-level entities: workshops, master library, audit). The missing role guard (`platform_router.dart:262-266`) means today *any* authenticated session can open every platform screen (data still server-protected). For org/plan/suspend screens this must be fixed in M1 with a `platformAdmin` router guard + test — without it, requirement 9's risk rating rises from low to medium.

**5. Technician offline decision (gap 4):**

| | Option A: wipe offline DB on switch | Option B: scope offline data per branch (recommended) |
|---|---|---|
| How | Clear all Drift tables when active workshop/org changes or on sign-out | Add `organisation_id`/`workshop_id` to every offline table (`offline_database.dart:26-111`); sync only replays ops for the active branch; per-branch pending counts in UI |
| Pros | Trivial; zero cross-branch leak risk; tiny change | No queued evidence ever lost; multi-branch tech works as designed; switch back finds drafts intact |
| Cons | **Loses unsynced evidence/assessments** on switch — unacceptable if a tech switches mid-shift; conflicts if switch is accidental | Local schema migration (Drift version bump); sync service must filter by active branch; switching UI must surface other branch's pending counts or users think work vanished |
| Risk | **High** (data loss is the worst failure mode for this app) | Medium (migration + filtering bugs, all testable offline-first) |

**Recommendation: B for branch/org switch by the same user; A (wipe) only on sign-out/account change.** i.e. scoped storage keyed by (user, org, workshop); signing out or signing in as a different user purges. Caveat: whether sign-out currently clears Drift is **UNCLEAR** (not verified — added to list below); if it doesn't, that's a pre-existing leak to fix in M1 regardless.

**6. Breakpoint standard:** adopt the **app-local token values — phone 600 / tablet 1024 / wide 1440** (`ws_tokens.dart:5-9`, `pt_tokens.dart:6-9`, identical in both admin apps) as the standard for all new org screens in workshop/platform apps. Reasons: both production shells (rail/dock switching at `ws_shell.dart:73`, `pt_shell.dart:120`) and their golden suites are built on them; the design_system alternatives (≥900 at `admin_chrome.dart:382`, ≥680 at `shell_dock.dart:36`, 1000/680 at `workshop_tokens.dart:141-144`) are component-internal densities that contradict shell behaviour if promoted. Technician app keeps its phone-first `PitTokens` scale (its shell is dock/rail by `bpMedium`, value UNCLEAR below) — new technician screens follow PitTokens, new admin screens follow 600/1024/1440, and design_system breakpoint constants get deprecated for *layout* decisions in M1 docs (specify in Part 4).

## New UNCLEAR items (additions for saved plan — not edited by me)

| Item | Add to |
|---|---|
| `PitTokens.bpMedium` numeric value; which breakpoint system wins per existing screen | `docs/enterprise-plan/open-questions.md` |
| `TrBreakpoints` values behind design_system alias (`tokens.dart:715-717`) | `open-questions.md` |
| Per-screen shell wrapping point in platform app; exact builders for workshop job sub-routes | `open-questions.md` (minor; blocks Part 3 route table precision) |
| Consumers of `adminShowcaseProvider` (`admin_providers.dart:38-47`) | `open-questions.md` |
| Whether technician sign-out clears Drift offline DB today | `open-questions.md` + blocks M1 technician-switch card |
| Exact `Membership` fields (`membership.dart` not read this session) and theme-construction entry points (`app.dart` files) | `open-questions.md`; theme entry points also needed by planned `M4-white-label.md` |
| Exhaustive per-workshop logo/colour asset search (grep-scoped negative only) | `open-questions.md` (extends existing Q-list branding item) |
