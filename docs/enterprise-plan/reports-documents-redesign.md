Status: DRAFT, last updated 2026-12-11

# Enterprise Inspection Reports & Supporting Documents — Redesign (Initiative R0–R5, PROPOSED)

Founder brief (2026-12-11): one comprehensive dynamic primary report per
inspection/report language; retire standalone Document Types + duplicate PDFs;
surface genuine supporting documents (incl. DOCUMENT evidence) with explicit
visibility. This is the first standalone reports doc in the plan (report flows
previously lived inside backend logic-spec + M4 branding) — no duplicate cards
elsewhere; M3 invoice PDFs and M4 branding rules still apply unchanged.

## 1. Verified current state

- **Duplicate generation (confirmed):** `PlatformJobDocumentService` loops
  `store.activeDocumentTypes()` (`jobs/PlatformJobDocumentService.java:56`) and
  generates one PDF per type from the same immutable snapshot (`generateOne:132`,
  storage key includes `documentTypeCode + language` `:185`). Document Types are
  managed at `/api/v1/platform/document-types`
  (`documents/PlatformDocumentTypeController.java:23`) with a platform UI page
  (`features/documents/document_types_page.dart`) — types define **no** distinct
  content, only duplicate renders. Legacy `ReportGenerationService` (JPA) also
  exists behind ReportService hybrid dispatch (Task 3 row 7).
- **Snapshot:** `platform_report_versions.snapshot_json/hash`
  (`PlatformJobStore.java:118-119,1457-1464`) pinned at approval; clean reader
  serves public reports (`CleanPublicReportReader`), legacy path delegates first.
- **Evidence:** client supports DOCUMENT mime category
  (`evidence_validation.dart:60,150-151`); clean publication includes only
  PHOTO/VIDEO (`CleanEvidencePublicationService.java:46,65,76`) — **DOCUMENT
  evidence never reaches customer reports** (workshop review can fetch it).
  Public derivatives are photo/video only (`PublicReportService.java:205-272`).
- **Report i18n:** `report_{en,ar,es,fr}.properties` + Thymeleaf templates
  (kept; M4 parameterises branding into the same templates).

## 2. Target: one primary report

Default output = **one PDF per published inspection version × requested report
language**, rendered dynamically from snapshot (categories/items/fields/options/
measurements/evidence of *that* snapshot — new disciplines appear with zero
renderer changes; no hardcoded discipline sections). Measurements render per
measurement record (field, unit, value+precision, band, derived result,
technician overall result) — never recalculated (C-initiative §8). Stages render
in template order with blocked/skipped stages shown with reasons (never as passed);
stage names come from template category data, not renderer literals.

## 3. Supporting documents (DOCUMENT evidence first-class)

Reuse evidence pipeline (per-item DOCUMENT attachments: battery-tester PDFs, OBD
reports, alignment reports, certificates). Report lists them per item with
name + secure download; **visibility matrix** (normative):

| Audience | PHOTO/VIDEO | DOCUMENT |
|---|---|---|
| Technician (own job) | ✓ | ✓ own uploads |
| Workshop admin | ✓ | ✓ |
| Org admin/area mgr (assigned branches) | ✓ | ✓ |
| Customer via public link | ✓ (existing) | **only if explicitly shared** per document (default: hidden) |

Sharing flag: per-evidence `customer_visible` boolean (new column, default false
for DOCUMENT, true-behaviour unchanged for PHOTO/VIDEO derivatives). No fabricated
certificates; no re-rendering documents as fake types. Job-level attachments:
deferred unless a requirement can't be expressed per-item (Q130).

## 4. Document Types module removal (R-phase)

Freeze creates immediately at R0; generation stops looping types in R1
(primary type only); UI module + endpoints deprecated (410) in R4 after
consumer grep; `platform_document_types` table retained read-only for history
(existing document rows keep serving by key) — drop only in legacy cleanup (M6-10 style evidence).

## 5. Template/document requirements (coordination, no new validation sprawl)

Per-item evidence rules remain the only mandatory-document mechanism in v1
(battery tester PDF = DOCUMENT evidence rule on that item, result-conditional where
supported). Template-level requirements only for whole-inspection documents —
recorded as Templates-initiative dependency (Q128 stages), not built here.
Optional documents never block completion/publication.

## 6. Workshop report management UX (target)
One primary report card: status (READY/GENERATING/FAILED — single generation,
not per-type progress), language selector, preview/download, retry (single),
share controls (link, PDF-download toggle as today), supporting-documents list
with per-doc customer-visibility toggles.

## 7. White-label + multilingual (unchanged owners)
Branding via M4 template parameters (org brand on primary report + public page);
report language explicit per generation (job preferred_language default override
at publish); Arabic RTL via existing templates/fonts; safety findings can never
be hidden by branding (M4 rule G §).

## 8. Phases & cards (PROPOSED)

| ID | Phase | Scope | Depends on |
|---|---|---|---|
| R0-01 | R0 | Freeze Document Types creates; generation counters proving duplicate types produce identical content hash per snapshot | — |
| R1-01 | R1 | Single primary generation (loop removal; PRIMARY type/code kept for storage compat) | R0-01 |
| R2-01 | R2 | DOCUMENT evidence publication path (derivatives/listing for documents, workshop-visible) | C4-01 evidence work |
| R2-02 | R2 | Customer sharing flag + public-report document links (signed, per-doc) | R2-01, M4-05 templates |
| R3-01 | R3 | Workshop report page simplification (one report, language, retry, sharing) | R1-01 |
| R4-01 | R4 | Document Types module removal (UI+API 410, then delete) | R1-01 + consumer grep |
| R5-01 | R5 | Historical regression (old multi-type links/PDFs still resolve; snapshot fixtures) | R1-01 |

Legacy `ReportGenerationService` JPA path retires with M2-03 hybrid split (already planned — no duplicate card).

## 9. Acceptance criteria (brief §12, verbatim checklist)

☐ One completed inspection → one primary PDF per version+language by default
☐ New category/item/discipline renders with zero renderer changes (fixture proof)
☐ Multi-field/multi-point measurements render per record (alignment + battery fixtures)
☐ DOCUMENT evidence accessible to authorized roles; customer visibility explicit, default hidden
☐ Mandatory per-item documents validate; optional never block
☐ Historical reports/links/PDFs unchanged and reachable
☐ Duplicate generation eliminated (one render per version+language; counters prove it)
☐ Branding + multilingual + RTL goldens green (M4/L6 suites include report fixtures)

## 10. Open decisions

- Q130 Job-level attachments: defer until a requirement can't be per-item (default).
- Q135 DOCUMENT default visibility: hidden from customers until shared (default above) — founder confirm. (Renumbered from Q131 on 2026-12-16 to resolve collision with signature-policy Q131.)
- Q136 Primary document type code naming for storage compat: **DECIDED in R1-01
  (2026-12-19): keep the first active type's code** - existing
  `platform_report_documents` rows and their storage keys stay valid and no new
  `PRIMARY` code is introduced (creates are frozen, R0-01); reordering or
  retiring types only affects future generations. (Renumbered from Q132.)
