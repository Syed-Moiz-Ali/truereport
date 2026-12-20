# 12 — Reports & Customer Experience Audit

*HEAD `d844a814` · code-level review; rendered PDF and public page UNVERIFIED (no running stack).*

## Pipeline (code-verified structure)

1. Technician completes → job results projected (`platform_job_results`), submission frozen (`platform_job_submissions`, `inspection_final_snapshots`).
2. Workshop reviews and publishes → report version generated from the immutable snapshot (`report_versions`, `ReportGenerationService`), PDF rendered with headless Chromium via Thymeleaf (`ReportPdfService`).
3. Document fan-out: `platform_report_documents` (Document Types were retired in R4-01 → the multi-type fan-out finding from earlier in this engagement is now superseded; verify the current single-document behaviour).
4. Delivery: public link (`platform_public_links`), QR, email, webhooks; customer page at `/r/**` and `/report/**` (GET permitAll, token-scoped, revocable).
5. Customer visibility of evidence: `V200__evidence_customer_visibility.sql` (a later migration than earlier reads) suggests customer-facing evidence visibility is now configurable; an earlier finding that DOCUMENT evidence never reaches the customer report must be re-verified at HEAD before repeating.

## Customer-experience assessment

| Criterion | Status |
|---|---|
| Report accuracy (customer/vehicle details) | UNVERIFIED runtime; data is snapshot-pinned by design |
| Category organization, results, measurements, defect text | CODE-PATH VERIFIED; rendering unverified |
| Evidence photographs / supporting documents | Partially code-verified; customer visibility re-check needed (V200) |
| Report versioning + published immutability | CODE-VERIFIED (version rows + current_published_version) |
| PDF readability / print formatting | UNVERIFIED (Chromium render not executed) |
| Public report responsiveness / localization / branding | UNVERIFIED; branding and language catalogs exist (M4, `report_*.properties`) |
| Secure sharing / revocation | CODE-VERIFIED token + status checks; runtime unverified |
| Customer-facing website / marketing | Marketing site work exists (M7-05) |
| Professionalism for a paying customer | **UNVERIFIED** — cannot be judged without rendering |

## Findings

| ID | Severity | Finding |
|---|---|---|
| RP-01 | P2 | Customer-facing quality (PDF readability, RTL, evidence completeness) is the least verifiable and most commercially visible area; it needs a rendered review with real data before pilot. |
| RP-02 | P3 | Historical drift between technician answers, workshop review and customer output is guarded by snapshots but not proven end-to-end in this audit. |
| RP-03 | P3 | Supporting documents may or may not reach the customer depending on the V200 visibility configuration; product intent should be written down explicitly. |

## Verdict

**RETAIN + VERIFY.** The snapshot→PDF→public-link pipeline is properly immutable and securable. Whether the final artefact is professional enough to sell is UNVERIFIED and must be judged on rendered documents.
