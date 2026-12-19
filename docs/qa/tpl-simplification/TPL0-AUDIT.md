# TPL0-01 - Audit re-verification (T1-T11) against the repo

- Card: TPL0-01 (TPL0), spec `docs/enterprise-plan/templates-redesign.md`
- Branch: `feat/tpl0-01-audit`, off `main@b74ac9e0`
- Date: 2026-12-19
- Scope: verification only. No product code, no schema, no endpoint changed.
- Method: read `templates-redesign.md` in full, searched the repository and all
  git history for the supplied T1-T11 audit, then re-checked every claim that
  does exist in the repo against the current code (post M1-M7, L and C/O work).

## 1. Source audit availability - STOP/BLOCKED condition

The supplied T1-T11 audit is not in the repository or in its history:

- `docs/enterprise-plan/templates-redesign.md:35` already records:
  "Supplied audit T1-T11: NOT VERIFIABLE here - the audit document is not in
  this conversation."
- A repo-wide search for `T11` / `T1–T11` finds only that line and the
  TPL0-01 card row (`templates-redesign.md:173`), plus unrelated technician
  "T1-T8" wave names.
- `git log --all -S "T1–T11" -- docs` shows the string only in commits where
  the document already carries that line (it was introduced with the document
  in `34c2e2d7`); no T1-T11 source document ever existed in git.
- The plan branch `docs/enterprise-plan` contains no T1-T11 document either.

Per the card rule ("STOP/BLOCKED if a T claim references a document section
that no longer exists - record NOT VERIFIABLE with reason"), every T claim is
recorded below as NOT VERIFIABLE. None is guessed or reconstructed from the
brief's §12/§13/§14 references.

Cards that depend on TPL0-01's T findings (`TPL1-01`, `TPL1-02`, `TPL3-02`)
cannot cite T evidence yet; they can use the §A re-verification in section 3.

## 2. T1-T11 verdicts

| Claim | Verdict | Evidence | Impact on later TPL cards |
|---|---|---|---|
| T1 | NOT VERIFIABLE | Source text absent from the repo and git history (`templates-redesign.md:35`); nothing to check against. | TPL1-01 / TPL1-02 / TPL3-02 cannot cite T1. |
| T2 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T3 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T4 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T5 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T6 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T7 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T8 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T9 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T10 | NOT VERIFIABLE | Same - source text absent. | Same. |
| T11 | NOT VERIFIABLE | Same - source text absent. | Same. |

Re-run this card when the T1-T11 audit text is supplied; the §A table below is
already current and does not need repeating.

## 3. Re-verification of the claims that do exist (`templates-redesign.md` §A)

These are the nine verifiable architectural claims the redesign document makes.
Each was re-checked against the current repo.

| # | Claim (as written in §A) | Verdict | Evidence (current repo) | Impact on later TPL cards |
|---|---|---|---|---|
| A1 | Services: `WorkshopTemplateService` (14tx, raw JDBC over `platform_templates/_versions/_items/_categories`), `PlatformTemplateService` (12tx), shared `TemplateRepository` | **CORRECTED** | Workshop side holds: 14 `@Transactional` annotations (`WorkshopTemplateService.java:68,73,120,127,156,190,216,315,376,395,404,423,428,456`), raw JDBC on `platform_templates` (`:76-84`), `_versions` (`:676-695`), `_items` (`:288-307`), `_categories` (`:291-298,519-525`). Platform service now has **14**, not 12 (`PlatformTemplateService.java:58,67,78,83,90,116,151,173,191,209,250,275,289,333` - JC-03 added `updateSelfService`). `TemplateRepository` is used only by the platform service (`PlatformTemplateService.java:31,41`); the workshop service uses `JdbcTemplate` directly (`WorkshopTemplateService.java:47,60`) - it is not shared between the two. | No material scope change, but TPL2-01/TPL3-01 must not assume the two services already share a repository - extraction is still the work. TPL1-01 edits `PlatformTemplateService`. |
| A2 | Two independently implemented editors: platform `templates_page`, `template_builder_page`, `template_diff`; workshop `templates_tab`, `template_builder_page`, `template_builder_panes`, `template_version_view_page` | **CONFIRMED** | All seven files exist exactly as named under `client/apps/platform_admin_app/lib/src/features/templates/` and `client/apps/workshop_admin_app/lib/src/features/templates/`. | TPL3-01 scope stands: one shared editor is still the work. |
| A3 | Versioning: template -> versions (`current_published_version_id`, status DRAFT/PUBLISHED/ACTIVE); items pinned by `item_version_id` (`:135-150,300-310`) | **CORRECTED** | The two status axes are conflated. Template status is `DRAFT/ACTIVE/RETIRED` (`V146__Unify_templates.java:38-39`), version status is `DRAFT/PENDING_APPROVAL/PUBLISHED/RETIRED` (`V100__platform_admin_clean_baseline.sql:205`; documented as the union in `TemplateStatuses.java:6-9`). `current_published_version_id` is set on publish (`WorkshopTemplateService.java:362-367`). Item pinning by `item_version_id` holds (`WorkshopTemplateService.java:300-307`, copy at `:602-608`; `TemplateRepository.java:513-518`); the claim's `WorkshopTemplateService.java:135-150` brackets version id + insert, `WorkshopTemplateService.java:300-310` brackets the item insert + audit. | TPL3-02 (status filter) and TPL1-02 (`PENDING_APPROVAL` governance) must use the two axes separately, not one status list. |
| A4 | Published-item validation enforced on the workshop path (`:247-259`), none found on the platform path | **CONFIRMED** | Workshop: `WorkshopTemplateService.java:247-257` (`publishedItem`, NOT_FOUND -> 422 `TEMPLATE_ITEM_RETIRED`), re-checked at publish `:327-348`. Platform: `replaceItems` validates existence and category link only (`TemplateRepository.java:464-521`, helpers `:695-702`); `publish` checks counts/name/translations/pending request but never item eligibility (`PlatformTemplateService.java:209-248`); `publishedItem` (which enforces PUBLISHED version + item, `PlatformContentStore.java:565-579`) is never called there. | TPL1-01 scope unchanged and now evidenced end to end. |
| A5 | Inclusion flags: workshop saves `included` for categories+items and filters execution (`:274-297,329,545-546`); platform-side treatment not found | **CORRECTED** | Workshop: category `included` is persisted from the request (`WorkshopTemplateService.java:274-277,291-298`), but the workshop item request has no `included` field (`api/TemplateItemRequest.java:7-10`); item rows are always written `TRUE` (`WorkshopTemplateService.java:303`) and copies preserve the stored value (`:602-608`); publish filters included items (`:327-331`, esp. `:329`), the version view filters items whose category or row is excluded (`:539-547`, esp. `:545-546`). Execution filtering is in `TechnicianStore.java:397-398` and `TechnicianStore.java:472-473`, not the template service. Platform: `included` **is** handled - categories (`TemplateRepository.java:412,414-419`), items (`TemplateRepository.java:511,513-518`), counts only included rows (`TemplateRepository.java:555-569`), `includedCount` exposed (`TemplateRepository.java:362-363`). | TPL1-01: the gap is item-eligibility validation, not missing inclusion plumbing - do not rebuild inclusion. TPL5-01: the execution filter to test is `TechnicianStore`, not the template services. |
| A6 | Governance: `platform_change_requests` (`V100:287`) + approve/reject with proposer-cannot-approve (`PlatformTemplateService.java:251-283`) -> one Platform Admin cannot publish global templates | **CONFIRMED** | Table at `V100__platform_admin_clean_baseline.sql:287`. Publish only creates a PENDING request and moves the version to `PENDING_APPROVAL` (`PlatformTemplateService.java:230-247`); approve rejects self-approval (`:250-273`, check `:257-261`); reject `:275-287` (the claim's `:251-283` brackets this block). | TPL1-02 scope unchanged; Q139 remains the founder decision. |
| A7 | Tests: `UnifiedTemplateWorkflowIntegrationTest`, `WorkshopTemplatesHttpCoverageTest`, `PlatformTemplateService{,Branches}Test`, `TemplateRepositoryTest` (5 files) | **CORRECTED** | All five still exist, but the templates package now has **six** test files - JC-03 added `TemplateSelfServiceMigrationTest.java` (`server/src/test/java/com/truereport/templates/config/`). | No scope change; TPL7-01 QA baseline is six files. |
| A8 | Seed: `TPL-30-GCC` in `DefaultChecklistSeeder.java:458-468` (idempotent count check) | **CORRECTED** | The idempotent count is `DefaultChecklistSeeder.java:460-461` and the insert is `:467-474` (code literal at `:471`) - the old range no longer covers the insert. | No scope change. |
| A9 | Job/technician chain: template version -> job (`template_version_id`) -> lazy checklist snapshot (`TechnicianInspectionService.java:1032-1036`) -> report snapshot | **CORRECTED** | Chain holds, lines moved: job FK `V146__Unify_templates.java:171-176` and `WorkshopJobService.java:153`; lazy pinned checklist is `TechnicianInspectionService.java:1185-1207` (persist at `:1204`, first-use callers `:306,:778`, read-only `:350` etc.); report snapshot built at `ReportSnapshotBuilder.java:145`, stored as `ReportVersion.snapshotJson` (`ReportVersion.java:38`). Lines 1032-1036 no longer contain snapshot code. | TPL5-01 (snapshot immutability) must cite `TechnicianInspectionService.java:1185-1207` + `TechnicianStore.java:397-398,472-473`; the old citation would prove nothing. |

Appendix tally: 3 CONFIRMED (A2, A4, A6), 6 CORRECTED (A1, A3, A5, A7, A8, A9), 0 NOT VERIFIABLE.

## 4. Corrections that change a later card's scope

1. **A5 -> TPL1-01**: platform inclusion already exists; TPL1-01 must add published/authorised item validation only (workshop parity), not inclusion plumbing. The execution-side inclusion filter lives in `TechnicianStore`.
2. **A1 -> TPL2-01/TPL3-01**: the two template services still do not share `TemplateRepository`; convergence/extraction is real work, not a wiring change. `PlatformTemplateService` has 14 transactional methods now.
3. **A3 -> TPL3-02/TPL1-02**: template status and version status are different axes; the status filter today accepts only `PENDING_APPROVAL` (`PlatformTemplateService.java:68-75`, `TemplateRepository.java:57-58`).
4. **A9 -> TPL5-01**: the snapshot evidence moved to `TechnicianInspectionService.java:1185-1207`.

## 5. Additional ground truth for later TPL cards (repo verification, not T claims)

- `platform_templates` has **no** `organisation_id`. `V194__master_content_organisation_ownership.sql:10-13` deliberately declined to add one (WORKSHOP templates inherit the tenant through their workshop). TPL2-01 must decide explicitly: derive the organisation through the workshop, or add the column with a documented reason that overrides V194 - never both.
- The scope CHECK is `PLATFORM/WORKSHOP` only (`V146__Unify_templates.java:40-41`); TPL2-01 needs a migration to widen it before an ORG scope can exist.
- `platform_template_versions.self_service_enabled` already exists (`V172__template_version_self_service.sql:12-13`) and is toggled at `PlatformTemplateService.java:333-343`. The §D row "if not covered by JC-03's column" is already covered - do not add a duplicate.
- Template `status` CHECK already includes `DRAFT` (`V146__Unify_templates.java:38-39`), although `TemplateStatuses.java:7` documents only ACTIVE/RETIRED for that axis.

## 6. Verification

- `npm run gate` - PASS 0 (run on this branch before the commit).
- Every `file:line` reference in this document was re-resolved against the
  working tree after writing (each cited line exists and contains the cited
  code). No reference points at a missing file or an out-of-range line.
- No product code changed: only this document and one PROGRESS.md session-log line.
