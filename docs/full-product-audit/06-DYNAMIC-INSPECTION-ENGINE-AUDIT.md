# 06 — Dynamic Inspection Engine Audit

*HEAD `d844a814` · This document supersedes earlier engine reviews in this engagement, which were written against older commits. Only items grepped/read **in this session** are marked verified-at-HEAD; the rest are labelled.*

## What the engine is at HEAD

- Content store: `platform_categories` / `platform_items` / `platform_item_versions` (+ fields, bands, evidence rules, option sets), authored in Platform Admin.
- Template layer: `platform_templates` → versions → categories → items, **plus stages** (`platform_template_stages`, `platform_template_item_stages` exist in the live schema inventory).
- Execution: technician job pins a template version; checklist DTO carries fields, options, bands, evidence rules and localized labels; assessments + measurements + evidence are stored per item; results freeze into report snapshots.

## Verified at HEAD (this session)

| Claim | Evidence |
|---|---|
| Template stages are a real persisted concept | `platform_template_stages`, `platform_template_item_stages` in migration table inventory |
| Technician renders a stage board and blocks progression | `job_stage_view.dart`, `stage_block_rules.dart`, PROGRESS TPL4 note ("the server mirror `isStageComplete` decides the prerequisite") |
| Measurement band suggestion is field-aware on the client | `inspection_models.dart:1039`, `item_assessment_logic.dart:31`, `item_measurement_section.dart:122` |
| Multi-point indexes are hardcoded | `TechnicianInspectionService.java:1629` seeds `FL, FR, RL, RR` for every multi-point item regardless of its location set |
| Skipped/unable items are recorded states | `item_skip_state.dart`, `item_skip_actions.dart` |
| Option-set writes are still partly backend-restricted | `PlatformOptionSetService.java:302` throws `OPTION_SET_BACKEND_DEFINED` |

## Assessed from earlier reads in this engagement (NOT re-verified at HEAD)

- Closed input-type set `SELECT, MULTI_SELECT, NUMBER, BOOLEAN, TEXT`; closed result codes (6); evidence types `PHOTO, VIDEO, DOCUMENT`.
- Band validation enforces min<max, non-overlap per field/unit/direction, but not gap-free ranges despite the error text.
- `decimalPlaces` is validated server-side but not applied in the technician input.
- Unsigned measurement keyboard (negative camber/toe hard to enter).
- `UNIT` option set is code-locked with no degree unit → alignment measurements not expressible without O-initiative changes.
- Issue-field `dependsOn` supports one parent field + one value.
- Evidence attaches per item, not per field.

These should be re-checked at the next HEAD before being acted on; they are recorded as **stale-risk** items in 17.

## Preset support (Visual / Measurement / Functional / Checklist)

- **Visual / Functional / Checklist:** supported by the generic rendering model (option fields, conditional requirements, evidence); no new engine needed.
- **Measurement:** supported with the limitations above (signed input, precision display, unit vocabulary, multi-parameter verdict aggregation are the real gaps).
- **Advanced sections** (multi-point, tyre-age, guide images, equipment, applicability) exist in the item editor; multi-point is the one with a verified defect.

## Discipline support summary

Same conclusion as the Master Library audit: the missing disciplines (wheel alignment, pre/post-drive stages, richer battery/electrical parameters) are **content + small model extensions**, not separate engines. Battery CCA/voltage/SOC, signed decimals and a degree unit are the concrete blockers; stages now exist for pre/road/post sequencing.

## Verdict

**RETAIN + EXTEND.** The engine is genuinely dynamic at the structural level (templates, items, fields, bands, evidence, stages all served from data). The residual hardcoding is a short, specific list headed by the multi-point index source. No rewrite is justified.
