# 08 — Backend & API Audit

*Phase C · HEAD `d844a814` · structural audit DONE; DB-backed tests BLOCKED (no Docker/MySQL). Backend compile at HEAD: PASS (`mvn -B -q -DskipTests compile`, exit 0).*

## Scale and shape

| Metric | Value |
|---|---|
| Main Java files | 575 |
| REST controllers | 56 |
| Endpoint mappings | 361 |
| Scheduled methods | 12 (worker-leased per M6-05) |
| Packages | 23 |

## Module inventory and verdicts

| Module | Role | Verdict | Notes |
|---|---|---|---|
| identity | Auth, users, memberships, org selection, password reset, TOTP (dormant) | **RETAIN** | Generic login errors, lockout (5/15 min), refresh rotation + reuse detection |
| tenancy | Organisations, workshops, branches, hierarchy | **RETAIN** | Tenant scoping enforced; M1 org model enforced by V164 |
| masterdata | Categories, items, versions, fields, bands, option sets, equipment, reasons | **CONSOLIDATE** | Already split in M2-03 per tracker; some legacy JPA paths remained in earlier reads (stale-risk, re-verify) |
| templates | Platform + workshop templates, versions, stages, maker-checker | **RETAIN** | See templates audit |
| jobs | Jobs, assignments, review, publish, documents, public links | **RETAIN** | Legacy `/workshop/legacy/jobs` path documented as frozen for M6-10 drops |
| technician | Pinned checklist, assessments, evidence, complete, sync, conflicts | **RETAIN** | Multi-point hardcode at `TechnicianInspectionService.java:1629` (verified HEAD) |
| inspections | Snapshot tables/services | **RETAIN** | 0 controllers; consumed by technician/reports |
| reports | Snapshot, PDF, public page, generation | **RETAIN** | Report language catalogs exist |
| delivery | Public links, QR, email, webhooks | **RETAIN** | Signed webhooks with SSRF guard per tracker |
| localization | Language registry, translation backlog, review desk API | **SIMPLIFY** | Static UI strings moved to bundled ARBs (L); desk remains for dynamic content |
| reference | Status/enum taxonomy | **SIMPLIFY** | Reads essential; four write endpoints still throw `backendDefinedCodes()` (128,154,178,200) while exposed |
| billing | Plans, subscriptions, invoices, payments, meters, dunning, suspension | **RETAIN** | Gateway is a seam; Q79 vendor pick outstanding |
| documents | Document types | **REMOVE (done)** | Retired R4-01: every endpoint answers 410 |
| media | Evidence storage, derivatives | **RETAIN** | File-upload validation paths exist |
| push | Device tokens + provider seam | **RETAIN** | Vendor credentials are deployment concerns |
| webhook | Outbound subscriptions/deliveries | **RETAIN** | |
| dataprivacy | Export/delete requests | **RETAIN + EXTEND** | No platform console UI yet (M6-09 follow-up) |
| governance | Config health, releases | **RETAIN** | Release lifecycle endpoints |
| shared | Security, i18n, audit, storage, mail, rate limits | **RETAIN** | Largest package (101 files) |
| seed / dev / demo | Seeders, dev init, demo org | **RETAIN** | Seed bypasses gates by design (bootstrap) |

## Code-level findings

| ID | Severity | Finding |
|---|---|---|
| BA-01 | P3 | Exposed-but-rejecting write endpoints in `reference` (dead API surface). |
| BA-02 | P3 | `OPTION_SET_BACKEND_DEFINED` still thrown (`PlatformOptionSetService.java:302`); the option-sets audit (O0-01) is signed off at HEAD, so confirm each remaining restriction is documented intent. |
| BA-03 | P2 | Backend tests need a MySQL instance; locally absent. CI has Testcontainers, but this audit could not execute the 280 server test files. |
| BA-14 | P2 | Documented shared-DB pollution: tracker records `ContentReviewBackfillCoverageTest` and `EntitlementEnforcementIntegrationTest` failing against the shared dev database. Reassessed stance: these are not automatically "pre-existing noise" to dismiss; they indicate the dev DB is not hermetic for suites and counters accumulate. They must be re-run against a clean container before any release. |
| BA-05 | P3 | Large services remain (e.g., `WorkshopTemplateService` 831 lines per earlier read); verify after M2-03 split. |

## Not verified

Runtime authorization matrix (role × endpoint), N+1 behaviour, transaction boundaries under concurrency, idempotency under retries, and file upload/download edge cases require a live stack. They are listed in 18 as planned runtime checks, not as passing.
