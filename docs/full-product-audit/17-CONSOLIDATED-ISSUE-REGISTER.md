# 17 — Consolidated Issue Register

*Deduplicated across 00–16. One row per underlying problem. Severity: P0 critical · P1 launch blocker · P2 significant · P3 minor · P4 optional.*

Legend: **CODE** = verified by source inspection this session · **DOC** = documented/claimed only · **BLOCKED** = could not be verified in this environment.

| ID | Severity | Class | Issue | Evidence | Status |
|---|---|---|---|---|---|
| C-01 | P1 | Process | No runtime end-to-end evidence for any of the 14 business flows in this audit; DB-backed tests, Playwright review and offline stress all BLOCKED (no Docker/MySQL/backend) | 05, 11, 18 | BLOCKED |
| C-02 | P1 | Commercial | Payment gateway is a seam only; vendor not chosen (Q79); no online payment | 13 CS-01 | DOC |
| C-03 | P1 | Commercial | No executed restore drill / staging proof | 09 DB-04, 13 CS-03 | DOC |
| C-04 | P1 | Security | No independent penetration test (M6-11 is readiness only) | 10 | DOC |
| C-05 | P2 | Docs | Stale documentation: `repo_map.md` (2026-11-30 @ `4f7ccfb`), CLAUDE.md package/backend lists, PROGRESS migration note (V185 vs V200) | 01 D-02/D-03, 14 EP-01 | CODE |
| C-06 | P2 | Data | Shared development DB is not hermetic; integration suites fail from accumulated rows/counters | 08 BA-14, 09 DB-02 | DOC |
| C-07 | P2 | Product | Data-rights export/delete has API but no operator console | 02 PA-03, 13 CS-02 | DOC |
| C-08 | P2 | Product | Technician has no change-password screen; 2FA surface differs per app (platform renders, workshop/technician error) | 04 TA-01/TA-04, 10 SEC-01, 14 EP-03 | CODE |
| C-09 | P2 | Data | Technician offline SQLite unencrypted (customer PII + media) — explicit protection decision missing | 04 TA-03, 10 SEC-02 | CODE |
| C-10 | P2 | Engine | Multi-point indexes hardcoded FL/FR/RL/RR regardless of item location set | `TechnicianInspectionService.java:1629` | CODE |
| C-11 | P2 | Reliability | No automatic sync retry/backoff; failed ops wait for a manual trigger (T-G4) | 11 OS-01 | CODE (re-check) |
| C-12 | P2 | Reliability | No evidence of storage-full handling; large binary evidence blobs | 11 OS-02 | CODE |
| C-13 | P2 | Supply chain | Dependency-vulnerability scan not run/verified | 10 SEC-03 | BLOCKED |
| C-14 | P2 | UX/Report | Customer-facing report quality (PDF readability, RTL, evidence, branding) UNVERIFIED — needs rendered review | 12 RP-01 | BLOCKED |
| C-15 | P2 | Process | Working tree not on `main` and has uncommitted enterprise-plan doc edits; several DONE cards exist only on unmerged branches | 00, 14 EP-02 | CODE |
| C-16 | P3 | Cleanup | `client/apps/admin_app` is an empty stale directory | 01 D-01, 07 UX-04 | CODE |
| C-17 | P3 | API | Exposed-but-always-rejecting write endpoints (reference create/retire ×4; option-set `OPTION_SET_BACKEND_DEFINED`) | `ReferenceService.java:128,154,178,200`, `PlatformOptionSetService.java:302` | CODE |
| C-18 | P3 | Config | Prod CORS not guard-validated; release URL guard only rejects localhost | 10 SEC-04/SEC-06 | CODE (re-verify) |
| C-19 | P3 | Auth | Reset token in URL query string | 10 SEC-05 | CODE |
| C-20 | P3 | UX | Two UI kits in technician; oversized files (`inspection_models.dart` >1.8k, template builders >1.4k) | 04 TA-05/TA-06, 15 | CODE |
| C-21 | P3 | Schema | 132 tables in one schema with convention-only module ownership; backup restore unexecuted | 09 DB-03/DB-04 | CODE |
| C-22 | P4 | Enum | Dark-mode support inconsistent (workshop pins light) | 07 UX-05 | CODE |
| C-23 | P4 | Docs | Audit brief assumes PostgreSQL; product is MySQL 8.4 | 01 D-04, 14 EP-05 | CODE |

## Resolved at HEAD since earlier reviews in this engagement (closed, not repeated as open)

| Former finding | Now | Evidence |
|---|---|---|
| Item sheet lost unsaved work on exit | Fixed: `PopScope(canPop: !hasUnsavedChanges)` | `item_sheet_form.dart:289`, `item_sheet_frame.dart:173-175` |
| "Skip" persisted nothing | Replaced by recorded skip/unable states | `item_skip_state.dart`, `item_skip_actions.dart` |
| Received evidence blobs never deleted | Storage lifecycle/cleanup added | `offline/storage_cleanup.dart`, `storage_lifecycle.dart` |
| Band chip ignored field | `bandForValue(value, {fieldCode})` | `inspection_models.dart:1039` |
| No workshop tenant switch | `tenant_switch.dart` + tests | `tenant_switch_test.dart` |
| Languages registry console overengineered | Removed with L5 legacy-localization removal; bundled en/ar/es/fr | platform feature folder gone; L2 notes |
| Document Types name-only fan-out | Retired module (410) by R4-01 | router + backend |

Count: 23 open (4×P1, 11×P2, 6×P3, 2×P4) + 7 resolved. No P0 was established; runtime security testing could not be performed, so no absence of P0 at runtime is claimed.
