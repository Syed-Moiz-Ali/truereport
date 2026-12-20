# 04 — Technician App Audit

*Phase B · HEAD `d844a814` · static audit at HEAD; every earlier finding re-checked in this session. Rendered review BLOCKED.*

## Surface

13 routes: `/signin, /jobs, /profile, /sync, /inbox, /sync/conflicts/:id, /jobs/new, /jobs/:id, /jobs/:id/items/:itemCode, /jobs/:id/summary, /jobs/:id/signature, /jobs/:id/completed, /unauthorized`. Features: `auth, inspection, jobs, profile, review, shell, sync`.

## Lifecycle at HEAD

Assignment invitation (accept/decline, version-checked) → implicit start on first saved assessment (`TechnicianStore.startJob`) → item sheets (visual/functional/measurement/checklist/questionnaire) → stage board when the pinned template has stages → summary blockers → signature → complete → workshop review (rejection returns job to `IN_PROGRESS`). Self-created jobs now exist (`/jobs/new`, JC-01..06).

## Re-verified at HEAD (this session)

| Capability | Status | Evidence |
|---|---|---|
| Unsaved-changes exit protection | **PRESENT** | `PopScope(canPop: !c.hasUnsavedChanges)` in `item_sheet_form.dart:289`, `item_sheet_frame.dart:173-175` |
| Skip / unable states recorded | **PRESENT** | `item_skip_state.dart` (`NOT_CHECKED`, notApplicable, unableToInspect), `item_skip_actions.dart` |
| Local evidence storage cleanup | **PRESENT** | `offline/storage_cleanup.dart`, `storage_lifecycle.dart` (policy retention to be confirmed) |
| Field-aware band suggestion | **PRESENT** | `inspection_models.dart:1039 bandForValue(value, {fieldCode})` |
| Stage board / conditional progression | **PRESENT** | `job_stage_view.dart`, `stage_block_rules.dart`, `platform_template_stages` / `platform_template_item_stages` tables |
| Change-password screen | **ABSENT** | grep in technician lib: 0 hits (workshop and platform both have one) |
| Multi-point index source | **HARDCODED** | `TechnicianInspectionService.java:1629` starts indexes with `FL, FR, RL, RR` regardless of the item's location set |
| 2FA challenge | **UNSUPPORTED** | Sign-in maps a challenge to an `unsupportedStep` error; server only issues one when `ADMIN_TOTP_REQUIRED=true` (default false) |
| Local offline DB encryption | **NOT FOUND** | Drift/SQLite store holds customer PII and evidence bytes without an encryption layer (data-protection decision outstanding) |

Resolved since earlier audits in this engagement (recorded, not repeated): exit-guard data loss, no-op skip, unmanaged evidence blobs, band chip mismatch, workshop tenant switch.

## Findings

| ID | Severity | Finding |
|---|---|---|
| TA-01 | P2 | No in-app change-password for technicians (only forgot-password). |
| TA-02 | P2 | Multi-point indexes are a fixed FL/FR/RL/RR list; an item whose location set differs gets incorrect indexes for indexed fields. |
| TA-03 | P2 | Offline store is unencrypted at rest (customer name, plate, photos/videos). Enterprise data-protection decision needed. |
| TA-04 | P2 | 2FA surface inconsistent across apps (platform renders a code field, workshop errors, technician errors). If `ADMIN_TOTP_REQUIRED` is ever enabled, workshop/technician TOTP users cannot complete login. |
| TA-05 | P3 | Two UI kits coexist (Torque + shared design_system) across technician screens. |
| TA-06 | P3 | `inspection_models.dart` remains a very large single DTO file (1,876 lines earlier in engagement; still the largest lib file at HEAD). |

## Evidence / verification

Unit and widget suites exist (93 test files, 31,002 lines) and the tracker reports 743 technician tests at a recent card. **I did not run the Flutter suite in this session** (time/environment); that is recorded as untested here, not passing. Offline stress scenarios (crash, restart, session expiry offline, reassignment while offline) are code-reviewed only and marked BLOCKED in 11.
