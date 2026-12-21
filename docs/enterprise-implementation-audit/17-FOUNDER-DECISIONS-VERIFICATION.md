# 17 - Founder Decisions Verification

Every approved decision recorded in `docs/enterprise-plan/00-decisions.md` (and its
superseding entries), independently checked against the current tree. Where a decision
is a business input rather than software, the row says so instead of pretending it was
verified. Classifications use the audit brief vocabulary.

| # | Decision (source) | Expected behaviour | Verified in repo | Classification |
|---|---|---|---|---|
| F1 | No prod data today (`00-decisions` #1) | Row-count re-verification before implementation | Only the local dev/test DB exists here; no production database is reachable from this environment | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| F2 | UAE, AED + 5% VAT (#2) | AED minor units, 500 bps VAT | `V174` seeds AED plans; `InvoiceMoneyTest` 3/3 (14900 fils -> 745 VAT); customer invoice PDF | VERIFIED_COMPLETE (test run pending, see 22) |
| F3 | Manual invoicing first (#3) | Gateway seam only; manual ledger becomes subscription state | `M3-08` `PaymentProvider` seam + `ManualPaymentProvider`; `PaymentWebhookIntegrationTest`; no live gateway; `M5-08` deferred on vendor pick Q79 | DEFERRED_BY_APPROVED_DECISION (for gateway) / VERIFIED for seam |
| F4 | Own-server Compose hosting, filesystem storage (#4) | Compose topology, FS storage, prod guard | `deploy/docker-compose.yml`; `FileSystemObjectStorage`; `ProductionSafetyGuard` requires filesystem + persistent volume | VERIFIED_COMPLETE (static) |
| F5 | Hybrid meters (#5) | Seats + jobs hard, storage + deliveries soft, server-side | `EntitlementService`: seat distinct-active hard (`:153-168`), jobs hard ONLINE / flagged REPLAY (`:126-147`), storage/deliveries soft | VERIFIED_COMPLETE (static) |
| F6 | Mid-market pricing (#6) | Founder-confirmed AED tiers | `V174` seeds PROPOSED STARTER/GROWTH/ENTERPRISE values; no founder sign-off recorded | REQUIRES_FOUNDER_DECISION |
| F7 | Team size / no fixed deadline (#7/#8) | Process inputs | Not software | NOT APPLICABLE |
| A1 | ADR-1 v2 tenant model | Organisation = tenant, workshop = branch, platform above | `organisations`, `organisation_memberships`, `workshops.organisation_id NOT NULL` (V161-V164) | VERIFIED_COMPLETE |
| A2 | ADR-2 schema target | `platform_*` for jobs/templates/master data; core extended | Platform stores in use; legacy tables still present by design | PARTIALLY_IMPLEMENTED (legacy drops deferred, M6-10) |
| A3 | Legacy deletion gate | No legacy deletion before 3 conditions | No legacy table dropped (only pre-plan cleanups V103/V114/V119/V122); M6-10 drops deferred | DEFERRED_BY_APPROVED_DECISION |
| A4 | ADR-3 billing | One subscription per organisation, server-side meters | `subscriptions` org FK UNIQUE (V174); `EntitlementService` | VERIFIED_COMPLETE (static) |
| A5 | ADR-4 white-label | Brand owned by org, inherited, subdomain v1, no per-tenant builds | `V177` org brand columns; `OrgBrandingService`; public branding; branch inheritance (no branch brand columns) | VERIFIED_COMPLETE (static); subdomain deployment pending |
| A6 | Customer/vehicle history per branch | No cross-branch merge in v1 | Customer/vehicle data stored per branch in job rows | VERIFIED_COMPLETE (static) |
| A7 | Six roles | PLATFORM > ORG_OWNER > ORG_ADMIN > AREA_MANAGER > WORKSHOP_ADMIN > TECHNICIAN | `OrgPermission`, `PlatformPermission`, `SecurityConfig`; see `19-ROLE-PERMISSION-MATRIX.md` | VERIFIED_COMPLETE |
| A8 | JWT v2 claims + two-level switch + audit | scope/oid/wid claims; select endpoints audit-logged | `JwtV2ScopeIntegrationTest`; `AuthService.select*` + `AUTH_SCOPE_SELECTED` audit (`AuthService.java:386-388`) | VERIFIED_COMPLETE (test run pending) |
| A9 | SSO not in v1 (fast-follow M5) | Deferred at v1, built in M5 | `M5-01`/`M5-09` implemented later (SsoLoginIntegrationTest) | VERIFIED_COMPLETE (fast-follow delivered) |
| A10 | Impersonation skipped at MVP | No act-as feature | Repo-wide grep: no impersonation code (only the plan text) | VERIFIED_COMPLETE |
| A11 | Seat rule unique active users | Same person in 2 branches counts once | `seats.countActiveSeatUsers` (`EntitlementService.java:164`) | VERIFIED_COMPLETE (static) |
| A12 | Area-manager rights | Assigned branches only + filtered reporting | `accessibleBranches` AREA_MANAGER assignment query (`CurrentUserService.java:247-267`); `JwtV2ScopeIntegrationTest`; workshop tenant-switch tests | VERIFIED_COMPLETE (test run pending) |
| N1 | NO 2FA (2026-12-10) | No enrol/verify/recovery UI; dormant server code, flag off | No TOTP enrolment UI in any client; platform login keeps the pre-existing dormant challenge surface; `admin-totp` flag off by default; no guard requires it | VERIFIED_COMPLETE |
| N2 | Suspension semantics #9 | Block new publish/jobs/users; keep login + public links | `SuspensionSweepTest`/`IntegrationTest`; `SuspensionPublicLinkTest`; `EntitlementService.requireActiveSubscription` | VERIFIED_COMPLETE (test run pending) |
| N3 | Upload limits #10 | prod 50/55MB, octet cap 50MB, client caps unchanged | `EvidenceUploadLimitInterceptorTest` 5/5, `UploadLimitConfigTest` 3/3, `EvidenceUploadLimitHttpTest` 3/3; `application-prod.yml` values | VERIFIED_COMPLETE (test run pending) |
| N4 | Technician can create jobs | POST /technician/jobs, forced assignee, ACCEPTED, consent, 20/h, toggles, offline replay | `JobCreationService.java:125-267`; `application.yml:241` (`JOB_CREATE_RATE_PER_USER_PER_HOUR:20`); JC-01..06 merged; offline queue retention in `offline_store.dart` | VERIFIED_COMPLETE (test run pending) |
| N5 | Consent required before submit | 422 without `consentGranted=true` | `JobCreationService.java:166-167` | VERIFIED_COMPLETE (static) |
| N6 | Suspended-org offline replay rejected-but-retained, syncs after reactivation | Rejected op retained, retry after reactivation | `EntitlementService.checkJobCreate` suspended 403 both contexts; `offline_store` keeps rejected payload/evidence (`JC-05`) `retryRejected()` | VERIFIED_COMPLETE (test run pending) |
| N7 | Template detail prefetch for offline | Details cached in Drift while online | `offline_store.dart:363-376` (`self_service_template:<versionId>` cache) | VERIFIED_COMPLETE (static) |
| N8 | History purge deferred (2026-12-15) | Purge only before public/external share | Not purged; condition documented. This audit cannot verify the old values are dead (no access to the original secrets) | DEFERRED_BY_APPROVED_DECISION |
| N9 | Localization simplification approved (L-D1..L-D5) | ARB static + DB dynamic; de dropped; queue safety-critical; shared l10n; sequencing | 16 ARB files (4 locales x 4 catalogs), `supportedLocales` ar/en/es/fr, no `de`; `uimessages` server module removed; dynamic translation worker kept | VERIFIED_COMPLETE (static) |
| N10 | M-track unhalted at M1-04 | Resume sequence after localization static objective | M1-04 enforce (V164) merged; M1-03 etc. merged | VERIFIED_COMPLETE |
| N11 | M1-04 backfill report approved; enforce authorised | 57 workshops -> 57 orgs; no-owner orgs accepted | `V163__Org_backfill` + `V164__Enforce_org_not_null`; `OrgBackfillMigrationTest` | VERIFIED_COMPLETE (test run pending) |
| N12 | Management-controlled technician assignment (2026-12-16) | One active branch; tech cannot select/switch; missing assignment -> blocked screen; transfer revokes; offline protected | Offline protection: yes. Transfer: `HierarchyService.transferUser` + M2-06 cockpit. **Not enforced**: select endpoints accept technicians, `accessibleBranches` returns all their memberships, login falls back to another membership | CONTRADICTS_APPROVED_DECISION (see DEC-02) |
| N13 | Automatic identifier/code generation (2026-12-16) | No technical code/id/slug/version input in creation forms; backend generates | Jobs, templates, versions, workshop slug yes. **Not for categories, items, option sets/values**: forms require a code and the server rejects absence (`MasterContentService.java:880-888`; `PlatformOptionSetService.java:95`; `item_create_page.dart:288-299`; `categories_screen.dart:512,566-567`) | CONTRADICTS_APPROVED_DECISION (see DEC-01) |
| N14 | Templates initiative governance | Founder approval before code; Q139-Q142 answered | 13 TPL cards implemented and merged, Q139-Q142 still listed as founder-open in `open-questions.md`; no approval entry in `00-decisions.md` | REQUIRES_FOUNDER_DECISION (governance record) |

## DEC-01 - independent confirmation (automatic identifiers)

Founder rule (2026-12-16): all internal entity identifiers and machine-readable
codes are generated by the backend; admins never type technical IDs, codes, slugs
or version numbers; APIs accept their absence during transition; existing codes,
system enums, unit codes, external integration IDs and business inputs
(VIN/plate/DTC/serial/observations) are preserved.

| Entity | Manual input found at HEAD | Server requires it? | Target | Status |
|---|---|---|---|---|
| Category | Platform app category sheet: required code field (`categories_screen.dart:512,566-567`) | Yes - `CATEGORY_CODE_REQUIRED` when neither code nor slug (`MasterContentService.java:880-888`) | Generated, hidden | CONTRADICTED |
| Inspection item | Platform app item create: required code field, auto-slug until touched, sent as `stableCode` (`item_create_page.dart:35-127,185,288-299`) | Yes - `ItemCreateRequest.stableCode` is `@NotBlank` (`ItemCreateRequest.java:13`); `CatalogItemRequest.code` `@NotBlank` (`:7`) | Generated, read-only/absent | CONTRADICTED |
| Option set | UI derives the code from the name (`option_sets_editors.dart:107-108`) | Yes - `requireCode(request.code())` (`PlatformOptionSetService.java:95`) | Backend-generated | PARTIAL (client-side derivation only) |
| Option value | UI derives the code from the label (`option_sets_editors.dart:143,179`) | Yes - `requireCode` (`PlatformOptionSetService.java:176`) | Backend-generated | PARTIAL (client-side derivation only) |
| Document type | Editor is edit-only with a fixed code; creates are frozen (`PlatformDocumentTypeController` 410) | No new input | Generated then frozen | COMPLIANT going forward |
| Legacy reasons/equipment/dropdowns | Server API still takes `request.code()` (`MasterContentService.java:659-746`) | Yes | Generated before/at clean-table migration | CONTRADICTED (server API) |
| Workshop | Form takes name/contact email only; org slug generated (`OrganisationSlugs`) | No | Generated | COMPLIANT |
| Template / version | No code input; version numbers server-allocated | No | Server-allocated | COMPLIANT |
| Job / inspection | No code input; `JOB-` reference server-generated | No | Server-generated | COMPLIANT |
| Measurement bands / evidence rules / stages / fields | Internal UUIDs only | No | Generated | COMPLIANT |

## DEC-02 - independent confirmation (management-controlled technician assignment)

Founder rule (2026-12-16): one active organisation+workshop assignment set by
management; technician cannot select/switch org or branch; missing assignment ->
blocked screen, no fallback to another membership; transfer revokes access;
historical jobs stay; offline work protected.

| Acceptance point | Evidence at HEAD | Status |
|---|---|---|
| Technician cannot change org/branch | **Runtime probe (live backend, dev seed):** technician login -> WORKSHOP; `POST /auth/select-organisation` -> **HTTP 200, scope=ORG**; `POST /auth/select-workshop` -> 200. Static: `POST /auth/select-organisation` and `/select-workshop` are `isAuthenticated()` only (`AuthController.java:130-146`); `selectOrganisation` accepts any caller with raw org access (`AuthService.java:315-334`, `CurrentUserService.java:292-305`); `selectWorkshop` accepts any caller with raw branch access (`AuthService.java:342-366`); evidence `evidence/dec02-runtime-probe.log` | **FAILS** |
| One active branch, resolved at login | Login auto-selects WORKSHOP only when exactly one branch is accessible; a technician with >1 active branch gets ORG scope (`AuthService.resolveLoginSelection:563-612`) | **FAILS for multi-membership** |
| Missing assignment -> blocked screen, no fallback | Login falls back to any remaining accessible branch/org membership; no technician-specific block exists (zero `TECHNICIAN` references in `AuthService`) | **FAILS** statically |
| Management transfer revokes old access | `HierarchyService.transferUser:502-544` moves the primary membership, revokes sessions, audits; M2-06 cockpit; `ManagementTransferIntegrationTest` 5/5 | PASSES |
| Assigned branch is read-only in the app | Technician app has no switcher/select calls (grep); assigned workshop chip | PASSES (client) |
| Historical jobs unchanged | Jobs keep their branch; transfer does not move jobs (`HierarchyService.java:526-530`) | PASSES |
| Offline work protected | Scope columns + sign-out keeps the unsynced queue (`offline_store.dart:248-286`) | PASSES |

The project's own `docs/qa/t-simplification/T11-READINESS.md:121-127` records the
same gap ("Server-side refusal for technician tokens is not implemented").

## Summary

- VERIFIED_COMPLETE: F2, F4, F5, A1, A4, A5, A6, A7, A8, A9, A10, A11, A12, N1-N7, N9-N11
- CONTRADICTS_APPROVED_DECISION: N12, N13
- DEFERRED_BY_APPROVED_DECISION: F3 (gateway), A3, N8
- REQUIRES_FOUNDER_DECISION: F6 pricing, N14 template governance record
- BLOCKED_BY_EXTERNAL_DEPENDENCY: F1 (production data check)
- PARTIALLY_IMPLEMENTED: A2 (legacy schema removal)
