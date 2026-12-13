# FINDINGS — AUDIT.2 new defects only (S0–S3)

## FIX.1 status (2026-12-13)

| ID | Status | Commit | Evidence |
|---|---|---|---|
| A-FF-10 secrets | **FIXED** | `1956a20d` | FIX1-VERIFY.md V-SECRETS-*; git grep old JWT/ENC/DB literals = 0 (CI ephemeral service creds excepted, documented) |
| A2-NEW-01 lost update | **FIXED** | `d8fa5165` | TechnicianAssessmentCreateRaceTest + TechnicianConflictResolveTest; V-RACE-01 |
| A-FF-03 backfill mass-enqueue | **FIXED** (empty-scope guard; per-item generate remains GAP-A3) | `d25bbf9f` | ContentBackfillGuardTest; V-BACKFILL-01/02 |
| A-FF-05 deactivate reason | **FIXED** | `eaf6ebec` | WorkshopDisabledAccessTest; V-DEACT-01/02 |
| D-FF-01 disabled sign-in | **FIXED** | `eaf6ebec` | V-DEACT-03 (existing token 401) / V-DEACT-04 (sign-in 403 WORKSHOP_DISABLED) |
| A2-NEW-03 German LIVE | **FIXED** (demoted + gate; translation completion remains content work) | `0a5cb1bd` | LanguageGoLiveGateTest; V-DE-01/02/03 |

## FIX.2 status (2026-12-13)

| ID | Status | Commit | Evidence |
|---|---|---|---|
| D-FF-02 second platform admin | **FIXED** | `2c949c2c` | PlatformAdminApprovalTest; FIX2-VERIFY.md V-ADMIN-01…06/V-TPL-01…07 (evidence/fix2/FIX2-verify.json) |
| A-FF-02 OpenAPI error contract | **FIXED** | `0873c487` | OpenApiContractTest; V-OPENAPI-01/02/04 (255 API ops, 0 missing error docs) |
| A-FF-01 `/r/*` surface | **FIXED** | `0873c487` | OpenApiContractTest public-paths test; V-OPENAPI-03 (12 paths, Public reports tag, 404/503 semantics) |
| GAP-U3 error/retry surfaces | **FIXED** | `4c991155` | New catalog/failed-jobs retry widget tests + pre-existing Workshops retry test; sweep notes in FIX2-VERIFY.md |

## FIX.3 status (2026-12-13)

| ID | Status | Commit | Evidence |
|---|---|---|---|
| D-C2/D-FF-11 offline drain | **FIXED** | `ac89da76` | sync_service_drain_test (clean/conflict/interrupt); FIX3-VERIFY.md V-DRAIN-01 |
| D-FF-03 minVideos hardcode | **FIXED** | `c70dbc26` | EvidenceRuleMinimumsTest; V-MINVID-01…03 |
| A-FF-04 guide-images 500 envelope | **FIXED** | `b48e24cd` | MultipartErrorContractTest; V-MULTI-01…04 |
| D-FF-04 publish-gate loop | **FIXED** | `4834862e` | TranslationPublishAggregationTest V-AGG-01 (one 409, ITEM+ISSUE_FIELD, state per issue); dialog 3-link widget test |
| D-FF-05 create-time translations dropped | **FIXED** | `4834862e` | V-TRANS-01…03 (PENDING_REVIEW rows + desk queue) |
| A-FF-01 /r/* 410 follow-up | **IMPLEMENTED** | `20087e51` | PublicLinkGoneTest; V-LINK-01…05 (unknown 404; revoked/rotated/expired 410) |

Remaining open (FIX.4 candidates): approvals inbox/diff viewer (IMP-09 residual), delivery allowlist surfacing (IMP-47/A2-NEW-04), readiness drawer with per-string generate (IMP-03 residual), offline transport edge cases beyond the drain (IMP-25 residual).

Known AUDIT.1/FULLFLOW defects are tracked in GAPS.md (OPEN/FIXED), not re-reported. Evidence in evidence/audit2/.

### A2-NEW-01 [S2] concurrency — create-vs-create lost update on first assessment save — **FIXED in FIX.1 (`d8fa5165`)**
Two sessions save the same item with `baseVersion=0`: both return 200; second overwrites first (DB: ATTENTION/50 rev2 wins over NO_ISSUE/100 rev1, D-CONC-02/03). Same window in sync path (FULLFLOW E21). After version ≥1, stale writers correctly 409 and sync correctly records conflicts (B-TEC-09B→B-CONF-06 resolution). Suspected file: `server/.../technician/TechnicianInspectionService.java` (assess/sync version check compares baseVersion to assessment.version which stays 0 after first save). Fix: increment version on first save or compare against serverRevision. Effort S. Impact: two technicians (or tech + retry) on one job can silently lose the first assessment.

### A2-NEW-02 [S3] documents — UI creates code from label, API requires explicit code (contract split) — **OPEN (deferred, IMP-49: server slugifies code when omitted)**
UI dialog shows Field code as “—” with no input; saving “A2 UI Doc” succeeded via UI and produced code `A2_UI_DOC` (status DRAFT), while identical direct API calls 422 CODE_REQUIRED (D-FF-09 for API). Clients integrating via API must guess the generation rule. Suspected files: `features/documents/document_types_page.dart`, `documents/PlatformDocumentTypeController.java`. Fix: server-side slug generation when code omitted (then D-FF-09 closes for both surfaces). Effort S.

### A2-NEW-03 [S2] i18n — German LIVE with ~99.8% English-identical bundles — **FIXED in FIX.1 (`0a5cb1bd`, demoted to SETUP + go-live gate; translation completion remains content work)**
All three DE bundles are effectively English (1529/1532, 1661/1664, 1851/1854 identical), yet de is LIVE in platform_languages and offered in every picker. Evidence: evidence/audit2/i18n-bundles.json, I18N.md. Fix: go-live gate on identical-ratio/coverage; retire or finish de. Effort S (gate) / L (translation).

### A2-NEW-04 [S3] delivery — opaque 403 for non-allowlisted recipients, no in-product guidance — **OPEN (UX backlog, IMP-47: surface allowlist + channel readiness)**
`POST deliveries` with a normal customer email → 403 “Real recipients are disabled; only configured test recipients are allowed” (D-DEL-05). Correct safety posture, but the API/UI gives operators no way to see the allowlist or request addition; workshop send flow cannot complete in default dev config. Fix: surface configured test recipients in delivery-channels response + admin settings note. Effort S.

### A2-NEW-05 [S3] jobs — checklist snapshot row materializes lazily (DB count 0 until first fetch) — **OPEN (deferred, IMP-46: eager snapshot materialization or documented lazy semantics)**
`platform_job_checklists` had 0 rows for a freshly created A2 job (both varchar/binary probes) despite job creation returning template snapshot data; rows appear after technician checklist fetch (sampled older jobs have rows). Any DB-side audit/count relying on immediate snapshot rows undercounts new jobs. Fix: materialize snapshot eagerly at job creation, or document lazy semantics in DATA contracts. Effort S.

### A2-NEW-06 [S3] languages readiness — “Content 0/2124” contradicts desk REVIEWED counts — **OPEN (deferred, IMP-48: label/unify readiness denominators)**
Languages page shows Content 0/2124 overall (0/531 per es/fr) while translation desk holds thousands of REVIEWED content rows and health backlog fell to 334. Two denominators, no explanation in UI. Suspected: `LanguageReadinessService` counts only live-approved overlays vs desk REVIEWED. Fix: label definitions (“approved for live” vs “reviewed”) or unify. Effort S.

## Re-verified still-open (not new — see GAPS.md)

D-FF-01 (empty-reason deactivate works; disabled-admin sign-in from FULLFLOW), D-FF-02 (approve 409 maker-checker, DB unchanged — B-TPL-05), D-FF-03 (video hardcode — B-TEC-03B blocked with photos-only pattern reproduced via 1-photo block; full 3-photo repro in FULLFLOW), D-FF-04 (gate loop reproduced in B-ITM publish loop), D-FF-05 (category Arabic still English in snapshot), D-FF-06 (fa picker LTR — FULLFLOW), D-FF-07 (B-TEC-06B pre-submission itemsAssessed=0), D-FF-08, D-FF-09→A2-NEW-02 refinement, D-FF-10 (B-CLEAN-CAT2 still 409), D-FF-11→refined by A2-NEW-01, D-FF-12 (localhost URLs in B-JOBA-PUBLISH4), D-FF-13 (board tap — not retested, still open), A-FF-01…13 (A-FF-04 guide-images 500 reproduced B-GUIDE-01; A-FF-05 deactivate {} reproduced B-WS-04; A-FF-03 backfill reproduced at smaller scale via dry-run counts in B-TR-05 — empty-body mass enqueue itself not re-executed to avoid another 11k jobs).


## CERT.1 closure (2026-12-13)

Audit closed at tag `v0.4.0-certified`. Fixed with commits (detail in the FIX.1/FIX.2/FIX.3 status tables above): A-FF-10 `1956a20d`, A2-NEW-01 `d8fa5165`, A-FF-03 `d25bbf9f`, A-FF-05/D-FF-01 `eaf6ebec`, A2-NEW-03 `0a5cb1bd`, D-FF-02 `2c949c2c`, A-FF-02/A-FF-01 `0873c487`, GAP-U3 `4c991155`, D-C2/D-FF-11 `ac89da76`, D-FF-03 `c70dbc26`, A-FF-04 `b48e24cd`, D-FF-04/D-FF-05 `4834862e`, /r/* 410 `20087e51`.

Still open (all UX/deferred — reasons in GAPS.md): A2-NEW-02 (IMP-49), A2-NEW-04 (IMP-47), A2-NEW-05 (IMP-46), A2-NEW-06 (IMP-48), D-FF-06/07/08/09/10/12/13, A-FF-06/07/08/09/11/13. A-FF-12 closed as a dirty-tree artifact (not a defect). No correctness/security blockers remain open.
