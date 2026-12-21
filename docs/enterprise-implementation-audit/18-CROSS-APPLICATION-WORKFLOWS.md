# 18 - Cross-Application Workflows

End-to-end flows stitched across the three Flutter apps, the Spring Boot
backend and MySQL. Each row is verified at the layer named; runtime evidence
comes from the 2026-12-21 suites (`22-TEST-EVIDENCE-REGISTER.md`).

| # | Workflow | Participants | Data path | Evidence at HEAD | Status |
|---|---|---|---|---|---|
| 1 | Platform provisions an organisation | platform app -> API -> DB | `POST /platform/organisations` -> `OrganisationService.create` (org + first branch + owner memberships + trial subscription, one tx) -> audit | `OrganisationCreateIntegrationTest` 7/7; `SecurityConfig` OWNER-only writes; client org screens green in the platform suite | VERIFIED (server) |
| 2 | Owner signs in and enters a branch | workshop app -> auth API -> JWT -> providers | login -> scope resolution -> select-organisation/select-workshop -> JWT v2 -> tenant-keyed providers | `JwtV2ScopeIntegrationTest` 8/8; `tenant_switch_test` ×9 green | VERIFIED, except an org user with no branch membership has an empty chooser (INT-01) |
| 3 | Admin creates and assigns a job | workshop app -> API -> DB -> technician inbox | `POST /workshop/jobs` -> `JobCreationService` -> pin at creation -> assignment + notification | `JobCreationTechnicianCoreTest` 3/3, `JobSecurityIntegrationTest` 31 run green; workshop create-job tests green | VERIFIED |
| 4 | Technician accepts and executes | technician app -> API -> pinned snapshot | accept -> checklist (pin.require) -> assessments/measurements/evidence -> summary -> signature -> complete | "`TechnicianJobCreateHttpTest` 21/21`, `SnapshotPinGuaranteesIntegrationTest` 8/8, technician suite 748 green | VERIFIED |
| 5 | Technician self-creates a job | technician app -> API -> DB | New Job form -> `POST /technician/jobs` (forced assignee, consent, toggles, 20/h) -> ACCEPTED | Same backend tests; new-job widget/goldens green | VERIFIED (server response lacks `source`, JC-02-SRC) |
| 6 | Offline create + inspect + sync | technician app Drift -> API | local job + ops (scoped) -> reconnect -> creates drained first -> id mapping -> dependents held -> rejected retained | Technician offline suite green (`offline_job_replay_test`, `sync_backoff_persistence_test`, `storage_lifecycle_test`); `offline_store.dart:248-286` | VERIFIED |
| 7 | Conflict resolution | technician app -> API | 409 -> sync_conflicts -> resolve KEEP_LOCAL/USE_SERVER | `TechnicianConflictResolveTest` 1/1; conflict screen tests green | VERIFIED |
| 8 | Review, approve, report | workshop app -> API -> report pipeline | review -> approve -> report version snapshot -> document generation (one primary) | `ReportServiceCoverageTest` 5/5, `StagedReportIntegrationTest` 1/1, PDF render tests green; workshop review tests green | VERIFIED (language regeneration blocked, R3-01) |
| 9 | Publish and share | workshop app -> API -> public web | publish -> public link token -> `/r/{token}` HTML/PDF -> QR -> delivery | `SuspensionPublicLinkTest` 1/1, `PublicReportCompletionTest` 8/8, `PublicReportPdfRenderTest` 3/3, `PublicLinkGoneTest` 1/1 | VERIFIED |
| 10 | Customer document sharing | workshop app -> API -> public report | toggle `customer_visible` -> signed document link | `PublicDocumentSharingTest` 1/1, `DocumentLinkSignerTest` 5/5 | VERIFIED |
| 11 | Template authoring -> job -> pin | platform/workshop apps -> API -> snapshot | draft -> publish (eligibility, translations, stages) -> job create pins full config | Template suites green (TPL1-01..TPL7-01); pin suite 8/8 | VERIFIED |
| 12 | Billing lifecycle | platform/workshop billing screens -> API -> DB | trial at org create -> invoice -> manual payment -> suspension sweep -> reactivation | Billing suites green (23 classes); `SuspensionSweep*`, `InvoicingIntegrationTest` 10/10 | VERIFIED (gateway live deferred) |
| 13 | Branding applied everywhere | org settings -> API -> apps/PDF/public/email | brand columns -> branding endpoints -> theme/PDF/public page | Branding suites green (10 classes); client branding tests green | VERIFIED (subdomain deployment pending) |
| 14 | Localization authoring and serving | platform editors -> worker -> DB -> apps | source en -> worker translate -> review -> publish gate -> ARB static / DB dynamic | L suites green; ARB tree verified; worker tests 12+5+4 green | VERIFIED |
| 15 | Management transfer of a technician | workshop/platform apps -> API -> DB | transfer summary -> transfer (reason, authz, session revoke, audit) -> tech login anew | `ManagementTransferIntegrationTest` 5/5; workshop transfer widget tests green | VERIFIED server-side; the select-endpoint gap (DEC-02) remains |
| 16 | Self-signup -> trial org | workshop app -> public API -> DB | request verification -> token -> complete -> org+branch+owner+trial -> wizard | `SignupIntegrationTest` 8/8, abuse 5/5, wizard tests green; `SIGNUP_ENABLED=false` by default | VERIFIED (dark until pilot gate) |

## Cross-application consistency checks

- Frontend, backend and DB agree on tenant identity: JWT v2 `oid/wid` ->
  `CurrentUser` -> branch-scoped queries -> rows carrying `workshop_id`/
  `organisation_id` (`JwtV2ScopeIntegrationTest`, `OrgBackfillMigrationTest` schema applied).
- Snapshot pinning is the single source of executed content across create ->
  execute -> report (`pin.require` at serving/saving/sync).
- Public pages read the same snapshot as admin views (`HybridParityTest` 2/2).

## Broken or incomplete cross-app connections

- DEC-02: technician branch binding is not server-enforced.
- INT-01: org branch chooser can be empty.
- R3-01: report language regeneration is not connected to any endpoint.
- M5-07: server push is not connected to the technician client.
