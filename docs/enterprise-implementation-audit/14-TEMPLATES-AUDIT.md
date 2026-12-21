# 14 - Templates Initiative (TPL0-TPL7) Audit

Audited at HEAD `5f914e2`. Plan source: `templates-redesign.md`.
Evidence: backend suite (`inventory/surefire-summary.tsv`), Flutter suites
(workshop 504, platform 556, template_editor package 27) green, and
`docs/qa/tpl-simplification/{TPL0-AUDIT,TPL7-READINESS}.md`.

**Tracker discrepancy:** PROGRESS's card table still shows all TPL cards as
PROPOSED, yet every TPL branch is an ancestor of `main` and the session log records
them DONE. The tracker table was never updated.

## Requirement checks

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| TPL0-01 | Audit re-verification of T1-T11 | `TPL0-AUDIT.md`: the supplied T1-T11 audit is not in the repo/history, so those 11 findings are NOT VERIFIABLE; 9 architectural claims re-verified (3 CONFIRMED, 6 CORRECTED) | PARTIALLY_IMPLEMENTED (source findings unverifiable) |
| TPL1-01 | Platform publish path enforces published-item + inclusion parity | `TemplateItemEligibilityTest` 4/4; `TemplateItemEligibility` is the single ownership rule; structured 422 `TEMPLATE_ITEMS_INVALID` | VERIFIED_COMPLETE |
| TPL1-02 | Governance decision record + publish restrictions | `TemplatePublishGovernanceTest` 6/6; change-request tables kept; Q139 implemented on its documented default (founder has not signed it) | VERIFIED_COMPLETE (Q139 unsigned) |
| TPL2-01 | Org template ownership + single availability predicate | `TemplateAvailabilityTest` 6/6; `OrgTemplateOwnershipIntegrationTest` 1/1; `V196` org ownership | VERIFIED_COMPLETE |
| TPL2-02 | Clone into permitted scope + provenance | `TemplateCloneProvenanceIntegrationTest` 5/5; `source_template_id` recorded | VERIFIED_COMPLETE |
| TPL3-01 | One shared editor implementation | `client/packages/template_editor` exists and is used by both apps; its suite 27/27 green | VERIFIED_COMPLETE |
| TPL3-02 | List/detail usage info + status-filter API fix | `TemplateUsageAndStatusFilterIntegrationTest` 1/1 | VERIFIED_COMPLETE |
| TPL4-01 | Optional stage configuration (schema + validator + UI) | `TemplateStageValidatorTest` 13/13, `TemplateStageIntegrationTest` 1/1; `V198/V199` stage tables applied | VERIFIED_COMPLETE |
| TPL4-02 | Road-test safety handling (blocked recorded, never passed) | `RoadTestSafetyIntegrationTest` 1/1; blocked rows carry reasons | VERIFIED_COMPLETE |
| TPL5-01 | Job/technician integration + snapshot immutability | Pin suite green (`SnapshotPinGuaranteesIntegrationTest` 8/8) plus template integration tests | VERIFIED_COMPLETE |
| TPL6-01 | Report integration fixtures for staged templates | `StagedReportIntegrationTest` 1/1 green (stage headings, blocked never PASS, Arabic RTL) | VERIFIED_COMPLETE |
| TPL7-01 | Cleanup + full QA readiness | `TPL7-READINESS.md`; all template suites green | VERIFIED_COMPLETE |

## Gaps

- TPL0-01's T1-T11 basis cannot be reconstructed - recorded honestly as
  NOT VERIFIABLE rather than guessed.
- Q139 (governance), Q140 (retired-template replay), Q141 (stages in pilot),
  Q142 (area-manager template edit) remain founder-open; the code uses the
  documented defaults. See `17-FOUNDER-DECISIONS-VERIFICATION.md` N14.
