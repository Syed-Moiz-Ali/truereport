# 13 - Categories & Items Initiative (C0-C8) Audit

Audited at HEAD `5f914e2`. Plan source: `categories-items-redesign.md` (§1-§32 +
2026-12-11 measurement update), `00-decisions.md` (automatic identifiers).
Evidence: backend suite (`inventory/surefire-summary.tsv`), platform suite 556 green,
`docs/qa/c-simplification/C0-AUDIT.md`, `C8-READINESS.md`.

## Requirement checks

| Req | Plan source | Expected | Actual at HEAD | Classification |
|---|---|---|---|---|
| C0-01 | §30 C0 | Independent audit of every C claim | `C0-AUDIT.md`: 42 claims -> 10 CONFIRMED, 30 CORRECTED, 2 NOT VERIFIABLE | VERIFIED_COMPLETE (audit deliverable) |
| C1-01a | §5 | Category edits isolated in a draft revision; activation gated; discardable | `V190 platform_category_versions`; `CategoryDraftRevisionTest` 6/6 green; `MasterContentService.java:188-221,291-320` | VERIFIED_COMPLETE |
| C1-01b | §21 | Legacy `nameAr/labelAr` fold-in retired once the translations map is authoritative | **Still active**: `mergeLegacy` at `MasterContentService.java:174,212,278,517` | PARTIALLY_IMPLEMENTED (C-DELTA-1) |
| C2-01 | §19/§20 | One authoritative config model (relational wins where snapshot-consumed) | `ItemConfigRepositoryTest` 16/16; `V195` keeps only severity_policy/applicability; `ItemVersionConfigAuthorityMigrationTest` 2 run / 2 skipped | VERIFIED_COMPLETE |
| C3-01 | §12/§16 | Presets (4) + duplication + preview | `ItemDuplicationTest` 1/1; preset/duplication widget tests green in platform suite | VERIFIED_COMPLETE |
| C3-02 | §28 + 2026-12-11 update | Measurement points are configuration, precision/bounds validated | Bands editor + precision validation delivered; **point labels are still hardcoded FL/FR/RL/RR** (`TechnicianInspectionService.java:1624-1638` seeds them regardless of item config) | PARTIALLY_IMPLEMENTED (MPI-01) |
| C3-03 | §12/§28 | Assembled draft payload, single tx, optimistic versioning | Assembled save with `expectedVersion` delivered (session log); `VERSION_CONFLICT` path; widget tests green | VERIFIED_COMPLETE |
| C4-01 | §8/§18 + update | Field-scoped bands, signed values, decimal precision, units, evidence rules, safety validation | `FieldRoleTest` 7/7; `EvidenceRuleNotesInvariantTest` 1/1; band validators in `ConfigValidators`; field-scoped bands in `FieldScopedOptionSet`-adjacent code and technician execution | VERIFIED_COMPLETE (except points, above) |
| C5-01 | §25/§26 | Full workflow compatibility pack (18 steps), offline labels frozen | `CompatibilityRegressionTest` 2/2; `CategoryItemMatrixQaTest` 1/1; `C5-01 compatibility pack` in PROGRESS | VERIFIED_COMPLETE |
| C6-01 | §23 | Tenancy ownership of categories/items; duplicate-to-customize | `MasterContentTenantOwnershipTest` 9/9; `V196` template ownership (from TPL2-01) | VERIFIED_COMPLETE (starter packs limited by open Q121) |
| C7-01 | §20 | Mirrored JSON columns dropped | `V195`; `ItemConfigRepository` reads relational authority | VERIFIED_COMPLETE |
| C8-01 | §31 | Full-matrix QA + readiness | `C8-READINESS.md`; platform suite green | VERIFIED_COMPLETE |
| C-ID | 00-decisions 2026-12-16 | Automatic category/item identifiers | **Not implemented**: category form requires code (`categories_screen.dart:512,566`; server `CATEGORY_CODE_REQUIRED` at `MasterContentService.java:880-888`); item form requires code (`item_create_page.dart:288-299`, sent as `stableCode` `:185`) | CONTRADICTS_APPROVED_DECISION (DEC-01) |

## Disciplines as configured content (one generic engine)

Verified: the GCC seeder defines 6 categories / 30 items on the same generic engine
(no per-discipline module): braking/tyres, electrical/battery, road test,
suspension/steering, body/interior, engine. Battery health (ELE-BAT-01), electrical
diagnostics (OBD-SCN-01, ELE-ALT-01), tyres (TYRE-SET-01, TYRE-CND-01), brakes
(BRK-PAD-01, BRK-ROT-01, BRK-HYD-01), visual (BOD-*), functional (INT-AC-01 etc.)
and road-test (ROA-*) items exist. Wheel-alignment measurements (camber/caster/toe)
and explicit pre-drive/post-drive stages are only partially represented; vertical
starter packs (Q121) and stages (Q141) remain founder/open items.

## Gaps

- **DEC-01 (HIGH)** - identifiers still typed by admins for categories and items.
- **MPI-01 (MEDIUM)** - multi-point labels are not configuration-driven.
- **ARCH-01 (LOW/MEDIUM)** - the §19 eight-service split of `MasterContentService`
  was not delivered (still 960 lines / 49 tx); no decision recorded to drop it.
- **C-DELTA-1 (LOW)** - legacy `nameAr/labelAr` fold-in still active.
