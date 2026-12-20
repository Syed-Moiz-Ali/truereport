# 15 — Architecture Simplification

*HEAD `d844a814` · module-level review. No rewrite is recommended without demonstrated benefit.*

## Method

For each significant module: what problem it solves, who uses it, whether it is required, connected, duplicative, overcomplicated, simplifiable, risky and customer-ready. Verdicts: RETAIN · SIMPLIFY · FIX · REFACTOR · CONSOLIDATE · REMOVE · EXTEND · DEFER.

## Applications

| Module | Verdict | Reasoning |
|---|---|---|
| Platform Admin app (46.9k lines) | **RETAIN + SIMPLIFY** | Required for tenant/master governance. Simplify: dead-but-exposed reference writes, legacy redirect table, data-rights console missing. |
| Workshop Admin app (34.9k) | **RETAIN** | The operational heart; complete job/staff/template/billing surface. |
| Technician app (35.2k) | **RETAIN + FIX** | Offline-first engine is strong; fix multi-point indexes, add change-password, decide offline encryption. |
| ui_gallery | **RETAIN** (non-product) | Design-system gallery only. |
| `admin_app` (empty) | **REMOVE** | Stale empty directory; delete to stop confusing discovery. |

## Shared packages

| Module | Verdict | Reasoning |
|---|---|---|
| auth | **RETAIN** | Shared session/refresh/guard logic; well-tested. |
| api_client | **RETAIN** | Single-flight refresh, error envelope. |
| l10n | **SIMPLIFY** | Bundled ARB migration (L) superseded the remote UI-message system; residual remote machinery should be confirmed gone or kept only where dynamic content needs it. |
| template_editor | **RETAIN** | Shared template editing (not documented in CLAUDE.md). |
| offline_sync vs app offline store | **CONSOLIDATE (investigate)** | Two offline layers exist (`packages/offline_sync` and technician `src/offline`); confirm which is authoritative to avoid parallel implementations. |
| design_system / core / domain / reference_data / video_compress | **RETAIN** | Shared foundations. |

## Backend modules

| Module | Verdict | Reasoning |
|---|---|---|
| identity, tenancy, jobs, technician, inspections, reports, delivery, media, push, webhook, billing, governance, dataprivacy | **RETAIN** (dataprivacy **EXTEND** with console) | Load-bearing modules with real consumers. |
| masterdata | **CONSOLIDATE** | M2-03 split claimed; verify no legacy JPA remains in `MasterContentService`. |
| localization | **SIMPLIFY** | Static UI localization left this module (L); keep dynamic content pipeline only. |
| reference | **SIMPLIFY** | Reads essential; exposed rejecting writes should be consolidated into one documented surface. |
| documents | **REMOVE (done)** | Retired 410 (R4-01). |
| seed/dev/demo | **RETAIN** | Bootstrap content by design. |

## Overengineering review (selected)

| Module | Problem solved | Genuinely required? | Duplicate? | Simplify? |
|---|---|---|---|---|
| Two template builders (platform 1,458 lines, workshop 1,551+746) | Author templates for two scopes | Yes, but one editor with capability flags would do | Yes, conceptually | Yes — consolidate when next touched |
| Reference taxonomy merged into option-set store | One physical taxonomy store | Yes | Historically duplicated (reference_domain dropped) | Already consolidated (V134) |
| Legacy redirect routes (~15 on platform) | Bookmark compatibility | Minor | No | Keep; cheap |
| Two UI kits in technician | Torque product kit + shared design_system | Not both | Yes | Simplify to one over time |
| Remote UI-message runtime | Was: runtime-editable UI strings | No longer (bundled ARBs) | Superseded | Confirm removal in workshop/technician |

## Code size signals

Largest app files remain multi-hundred-line pages (`inspection_models.dart` >1,800 lines; platform/master_library and localization pages in the thousands in earlier reads). These are maintainability problems (P3) rather than correctness problems.

## Verdict

**No architectural rewrite justified.** The modular monolith + shared packages design fits the team and product. The highest-value simplifications are: delete the empty app directory, consolidate the two template builders when next touched, confirm a single offline layer, and finish removing the superseded remote UI-message runtime.
