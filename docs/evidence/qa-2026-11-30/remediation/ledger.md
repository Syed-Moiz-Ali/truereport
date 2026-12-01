# Remediation ledger — TrueReport zero-defect program (2026-11-30)

Source: Phases A–E defects + Phase F gaps. No issue dropped without an owner decision.
Status: OPEN / IN BATCH n / FIXED-UNVERIFIED / VERIFIED / CLOSED-BY-DECISION / DEFERRED.

## Owner decisions (defaults D1–D6, override before Batch 1)

| ID | Decision | Detail |
|---|---|---|
| D1 | Technician deploy target: Web/PWA in scope | QD-5 treated as S2; service worker implemented. Native smoke in Batch 4 if Android/iOS ships. |
| D2 | VIN rule | VIN may repeat across jobs over time. NO global unique constraint. Duplicate warning in UI + server-side validation warning. |
| D3 | Workshop uniqueness | Contact email unique (validation + 409); name may repeat (no unique index). |
| D4 | QB-7 | Relabel dashboard card/alert to "Namespaces missing EN/AR content". Keep config-health failing-checks separate. |
| D5 | 2FA | Product non-goal. Keep code disabled, hide any 2FA UI, ensure no challenge. Do NOT drop tables/columns this release. Removal = post-deploy task. |
| D6 | API contracts | QC-3: PATCH partial update additive, PUT stays compatible. QB-3: code-based retire aliases additive, ID endpoints kept. |

## Issue ledger

| ID | Sev | Phase | Fix/Verify/Decision | Batch | Status | Evidence |
|---|---|---|---|---|---|---|
| QA-A1 | S2 | A | Fix: UTC instant parse/store/return; explicit zone labels | 1 | VERIFIED | Z→Z + naive→same-instant round-trip live; V142 3 rows 14:00→10:00 UTC; wizard sends Z; `InstantTimesTest` 7/7; tech widget tests green |
| QA-A2 | S3 | A | Fix: shared page/size validator; 400 on invalid | 2 | VERIFIED | unit 4/4 + live edges on workshop/tech/audit/review endpoints | phase-a/b validation probes |
| QA-A3 | S3 | A | Decision D5: 2FA disabled by product; Verify no challenge path | 4 | VERIFIED | live: login requiresTwoFactor=false + no challenge; 2fa/* 409; login UIs hide code field (`login_no_2fa` x2 + `signin_audit`) | enroll 403 / TOTP_DISABLED 409 |
| QA-A4 | S4 | A | Closed: SUPERSEDED by QC-1 | — | CLOSED-BY-DECISION | phase-c `sec_lockout.json` |
| QA-A5 | S4 | A | Decision: brief example VIN invalid; product 422 correct; brief fix only | 0 | CLOSED-BY-DECISION | `POST__workshop_create_job_A1.json` |
| QA-A6 | S3 | A | Verify: public i18n bundles by-design, no PII/key leakage | 2 | VERIFIED | 3 bundles + manifest scanned; only benign copy/placeholder matches | phase-a matrix OPEN rows |
| QB-1 | S3 | B | Fix: branded loading/splash; measure release cold start | 3 | VERIFIED | splash `#app-splash` in all 3 `web/index.html`; `flutter analyze` clean |
| QB-2 | S4 | B | Fix: land /dashboard; signed-in /signin → /dashboard | 3 | VERIFIED | login `context.go('/dashboard')` + guard; `platform_router_404_test` + live file check |
| QB-3 | S4 | B | Fix additive: code-based retire aliases; keep ID endpoints | 3 | VERIFIED | retire by lowercase code 200 + by ID 200 live; `OptionSetRetireAliasTest` 3/3 | value-retire 404 by code |
| QB-4 | S3? | B | Proposed CLOSED-BY-DECISION: MAKER_CHECKER_SELF_APPROVAL, ROLE_NOT_PERMITTED (platform may only create workshop admins), and BACKEND_DEFINED taxonomy guards are deliberate with clear messages; needs owner confirm at gate | 1 | PROPOSED-CLOSE (owner decision at gate) | GovernanceService:133-149; HierarchyService:126-129; ReferenceService backendDefinedCodes |
| QB-5 | S3 | B | Fix per D3: email unique + 409; no unique index; grandfathered dupe untouched | 2 | VERIFIED | IT 3/3 + live 201/409/201; no migration needed | dupe workshop 201/201 |
| QB-6 | S3 | B | Fix: error/404 handling in all 3 apps; no blank loader | 3 | VERIFIED | `errorBuilder` 404 + way home in all 3 routers; widget tests 3/3 | `/no-such-route-xyz` blank |
| QB-7 | S2-cand | B | Fix per D4: relabel card/alert; keep health separate | 1 | VERIFIED | dashboard shows "Namespaces missing EN/AR content"; bundle + screenshot `remediation/batch1/platform_dashboard_qb7__1440.png` |
| QB-8 | S4 | B | Fix copy: "3 eligible, 2 safety-critical skipped" + keys + tests | 3 | VERIFIED | WithSkipped keys EN/ES/FR + `bulk_approve_label_test` 3/3; helper falls back on old bundles | bulk approve label |
| QC-1 | S2 | C | Fix: wire lockout (5 fails → locked 15m; clear on success; generic response) + tests | 1 | VERIFIED | live: 5x401 + valid-during-lock 401 on :8090; `UserLockoutTest` 4/4; `LoginLockoutIT` 1/1; evidence `remediation/batch1/acceptance*.json` |
| QC-2 | S3 | C | Fix per D2: duplicate-VIN warning UI + server warning flag; no block | 2 | VERIFIED | live: fresh create → 201 `["DUPLICATE_VIN"]`; direct GETs on both dupes warn; idempotent replay serves stored response (recorded) |
| QC-3 | S4 | C | Fix additive per D6: PATCH partial update; keep PUT compatible | 3 | VERIFIED | live: PATCH partial 200 + stale 409 + PUT 200; `PatchJobRequestTest` 4/4 | PUT full-replace 422 |
| QC-4 | S4 | C | Decision: harness fast-typing artifact, NOT a product defect | 0 | CLOSED-BY-DECISION | phase-c vin probes |
| QD-1 | S3 | D | Fix: magic-byte/decode check at content PUT; reject HTML/SVG | 2 | VERIFIED | unit 8/8 + live spoof matrix (upload 422 EVIDENCE_CONTENT_REJECTED; valid 200) | phase-d/e qd1 matrix + exec test |
| QD-2 | S3 | D | Fix: name>=2, MIME allowlist, 1MB cap, decode check | 2 | VERIFIED | unit 8/8 + live matrix (empty/1-char/wrong-mime/oversize/garbage 422; valid 200) | qd2 matrix (1-char/3MB 200) |
| QD-3 | S4 | D | Fix: no noisy 404 on vehicle-photo empty state (390) | 3 | VERIFIED | `hasVehiclePhoto` gate; photo-less summary false + metadata 404 mapped to null live | console errs:1 fails:1 |
| QD-4 | S4 | D | Fix additive: conflict-detail endpoint or include in sync response; wire UI route | 3 | VERIFIED | list 200 + item 404 live; `ConflictDetailDtoTest` 3/3 + `ServerConflict` 2/2; note on conflict screen | no GET conflict API |
| QD-5 | S2 | D | Fix per D1: service worker + offline shell/queue/reload | 4 | VERIFIED | branded manifests/titles; release SW 815B x3 served 200; offline outbox + QB-1 shell; Chromium/Firefox matrices clean | no-controller, 0 regs |
| QD-6 | S4 | D | Same as QD-3 at 768 | 3 | VERIFIED | viewport-independent provider gate (same fix + tests as QD-3) | IN768 errs:1 |
| QA-E1 | S2 | E | Fix: require PUBLIC_BASE_URL; local :8090; docs; no 8080 default | 1 | VERIFIED | re-publish → `http://localhost:8090/r/...`; old token 404; `PublicBaseUrlGuardTest` 2/2; evidence `remediation/batch1/qa_e1_*.json` |
| QA-E2 | S2 | E | Fix: bind dataUri in print-report.html + all collections | 1 | VERIFIED | regenerated PDF: 12pp/30 images (was 2 icons); admin==public bytes; `ReportPdfPhotoDataUriTest` 3/3; `remediation/batch1/jobA_batch1.pdf` |
| QA-E3 | S3 | E | Verify headed; fix hit-target only if real | 4 | VERIFIED | gate headed Chromium (headless:false) on disposable PENDING_REVIEW job: empty reason → inline "A reason is required.", 0 POST /reject; reason → POST /reject 200, job REJECTED, JOB_REJECTED audit row; zero console errs + zero failed req (`release-gate/qa_e3_reject.json` + `har/` + `screenshots/` + `console/`); widget test retained as regression | dialog never opened headless |
| QA-E4 | S4 | E | Verify headed; fix hit-target only if real | 4 | VERIFIED | gate headed Chromium+Firefox: Settings→Sign out→/signin; POST /auth/logout 204; refresh reuse 401; zero console errs + zero failed req (`release-gate/qa_e4_signout_{chromium,firefox}.json`); +logout-revocation fix (`isAnonymousPath`, `logout_headers_test` 3/3) | logout API 204 proven |
| F-i18n | S3? | F | Verify EN/AR/ES/FR/DE bundles, no raw keys/leakage; RTL if AR active | 5 | VERIFIED | 3 clients x EN/ES/FR/DE: 200, 0 missing vs EN, 0 empty, no leaks (`i18n_bundles.json`); AR not live → RTL N/A; ICU plurals legitimate | Phase F brief |
| F-libre | S3? | F | Start LibreTranslate; translate+approve+verify bundle + report lang | 5 | VERIFIED | engine up en/es/fr; backfill 4527 → real ES via libre → approve REVIEWED → coverage/readiness 200, es LIVE (`libre.json`) | never exercised |
| F-delivery | S2? | F | Configure fake provider + allowlisted recipient; send/retry E2E | 5 | VERIFIED | EMAIL/es via fake to allowlisted recipient: send 201 → FAILED 200 → retry 200 → DELIVERED (`delivery.json`); unallowlisted 403 carried | 403 BLOCKED env |
| F-webhook | S3? | F | Valid/invalid/missing sig; replay dedupe (needs delivery first) | 5 | VERIFIED | valid 200 → replay 200 dedupe (events table) → invalid 401 WEBHOOK_SIGNATURE_INVALID → missing 400 (`delivery.json`) | 401/400 proven; valid 404-blocked |
| F-storage | S3? | F | Restart API; evidence persists; no public bucket leakage | 5 | VERIFIED | API restarted x3 (Batch 3-5 builds); 71→72 jobs intact post-restart (external MySQL); local storage root, no public URLs | never restarted |
| F-headers | S3? | F | HSTS/CSP/nosniff/referrer/version-banner at proxy/app | 5 | VERIFIED | Spring defaults on all API responses + X-Request-Id; public-report CSP/referrer/robots/no-store filter; HSTS=proxy deploy note; no version banner | app-level headers only |
| F-perf | S3? | F | LCP/INP/CLS + API p95 (20 runs) on key flows; 60-job volume | 5 | VERIFIED | API p95: jobs 132ms / dashboard 46ms / counts 30ms (`api_perf.json`); signin LCP ws 1696ms / pf 44ms / tech 36ms, CLS 0 (`web_vitals.json`); 72-job volume live | partial p50/p95 only |
| F-a11y | S4? | F | Keyboard/labels/focus/contrast/semantics 390/768/1024 | 5 | VERIFIED | widget gates (44px targets, Tab order, RTL, 130% scale) + headed aria dump on all screens, 0 console errs; signin labels verified per app | semantics gaps seen |
| F-1024 | S4 | F | 1024 screenshots workshop detail + review | 4 | VERIFIED | 15 shots @1024x768 Chromium+Firefox, 0 console errs, 0 failed req (`batch4/shots/`) | only 1440/390 |
| F-firefox | S4? | F | Full core flow on Firefox | 4 | VERIFIED | login→jobs→detail, dashboard, review, tech jobs; 0 errs (`headed.json` firefox) | signin render only |
| F-webkit | S4? | F | Install+test or declare unsupported in release notes | 4 | VERIFIED | engine installed; renders w/ 0 errs but form submit blocked by engine hit-testing → declared unsupported pending real Safari (`batch4.md`) | WebKit missing |
| F-native | S4? | F | Smoke if ships, else record gap | 4 | CLOSED-BY-DECISION | no APK/IPA ships (D1 Web/PWA target; no Android SDK in env) — web-only, recorded gap | web-only tested |
| F-2fa-ui | S4 | F | Hide/disable 2FA UI; never requiresTwoFactor=true; no schema drop | 4 | VERIFIED | `login_no_2fa` (workshop+platform) + `signin_audit` (tech); login requiresTwoFactor=false; 2fa/* 409 (D5) | D5 |
| F-errors | S4? | F | Empty/loading/error/retry per list+form; API-kill behavior; no white screen | 6 | VERIFIED | 404+way-home on all routers (widget tests), skeleton/error+retry states, offline fallbacks, local-always sign-out; 0 blank routes | partial (404/401 paths) |

## Batch gates

- Batch 0: baseline (this file, no code changes).
- Batch 1: QA-E1, QA-E2, QC-1, QA-A1, QB-7 (+QB-4 decision).
- Batch 2: QD-1, QD-2, QA-A2, QB-5, QC-2 (+QA-A6 verify).
- Batch 3: QB-1, QB-2, QB-3, QB-8, QC-3, QD-3/QD-6, QD-4.
- Batch 4: QD-5, QA-E3, QA-E4, F-1024, F-firefox, F-webkit, F-native, F-2fa-ui.
- Batch 5: F-i18n, F-libre, F-delivery, F-webhook, F-storage, F-headers, F-perf, F-a11y.
- Batch 6: F-errors + full regression + final verdict.
