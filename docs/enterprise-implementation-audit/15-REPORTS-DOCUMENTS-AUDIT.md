# 15 - Reports & Documents Initiative (R0-R5) Audit

Audited at HEAD `5f914e2`. Plan source: `reports-documents-redesign.md`.
Evidence: backend suite (`inventory/surefire-summary.tsv`), workshop suite 504 green.

## Requirement checks

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| R0-01 | Freeze Document Types creates; prove duplicate types render identical content per snapshot | Creates are gone: the whole module now answers 410 (`PlatformDocumentTypeController`). Snapshot hash proof lives in `JobSecurityIntegrationTest.duplicateDocumentTypesRenderIdenticalContentFromOneSnapshot` (class green: 31 run / 1 skip) | VERIFIED_COMPLETE |
| R1-01 | Single primary document per report version + language | `PlatformJobDocumentService` generates exactly one primary document (`:63-80`, no loop over active types); Q136 decided (keep first active type's code); `ReportServiceCoverageTest` 5/5 | VERIFIED_COMPLETE |
| R2-01 | DOCUMENT evidence publication path (workshop-visible) | `CleanPublicReportReader` filters on `customer_visible` for documents (`:158,170`); workshop evidence listing includes DOCUMENT (`WorkshopJobAdminService.java:1026`); `PublicDocumentSharingTest` 1/1 | VERIFIED_COMPLETE |
| R2-02 | Customer sharing flag + signed public document links | `V200__evidence_customer_visibility.sql` applied; per-document toggle endpoint (`WorkshopJobAdminService.java:1043-1055`); `DocumentLinkSignerTest` 5/5; default hidden | VERIFIED_COMPLETE |
| R3-01 | Workshop report page: one card, language, retry, sharing | One `ReportSummaryCard` + `ReportSharingCard`; workshop suite green. **Blocked action:** changing the language a report is generated in has no server endpoint (retry/publish accept no language) - reported, not invented | PARTIALLY_IMPLEMENTED |
| R4-01 | Remove Document Types module (UI + API 410, then delete) | UI removed; every endpoint returns 410 `DOCUMENT_TYPE_RETIRED` (`PlatformDocumentTypeController.java:28-58`); `DocumentTypesRetirementTest` 2/2; table retained read-only for history (drop deferred to M6) | VERIFIED_COMPLETE (table drop deferred by design) |
| R5-01 | Historical regression: old multi-type links/PDFs still resolve | `HistoricalReportRegressionTest` 3/3; `HistoricalSnapshotFixtureTest` 2/2 | VERIFIED_COMPLETE |

## Real generation vs smoke tests

The suite renders real PDFs from completed-job snapshot fixtures, not just negative
token checks: `PublicReportPdfRenderTest` 3/3 (en/ar/es/fr, RTL),
`BrandedReportRenderTest` 4/4 (branded vs default), `StagedReportIntegrationTest` 1/1,
`HistoricalSnapshotFixtureTest` 2/2. These are execution-level evidence at HEAD.

## Gaps

- **REP-01 (LOW)** - `ReportAdminDto.pdfReady` is derived only from an active link
  (`ReportService.java:109-112`), not from the snapshot being renderable; the
  PDF endpoint can still 409 for a link whose snapshot is empty. The unmerged
  `feat/m0-09` commit `0574ab88` fixed exactly this guard but never reached main
  (its legacy-dispatch half is structurally superseded by the M2-03B split).
- R3-01's language-regeneration action needs a server endpoint before it can be
  completed (a missing requirement, not a broken control).
