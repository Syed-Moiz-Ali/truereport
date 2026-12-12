# QA progress log — demo readiness 2026-12 (append-only, newest at bottom)

## Header (Phase 0.4)
- Date: 2026-12-12 (local, PKT)
- Repo: E:\syed_moiz_ali\bitlogix\truereport
- Code base: main @ a5522eb9 (v0.3.0) + uncommitted TRAN.1 removal in tree
  (transitions screen/flag removed — expected by P-RED-01)
- App versions: technician 0.3.0+1 · workshop 0.3.0+1 · platform 0.2.0+1
- Server: 0.2.0-SNAPSHOT, Spring Boot, profile dev, MySQL 3306 (already running)
- URLs: API http://127.0.0.1:8080 · LibreTranslate http://127.0.0.1:5000 ·
  platform http://127.0.0.1:8143 · workshop http://127.0.0.1:8144 ·
  technician http://127.0.0.1:8145
- All apps run with --dart-define=API_BASE_URL=http://127.0.0.1:8080
  (client/packages/auth/app.env devtunnel intentionally NOT used)
- Accounts: platform@ / admin.a@ / tech.a@ / admin.b@ truereport.test,
  password Truereport#Local123 (dev seed)
- Workers: A=Phase1 platform -> PROGRESS-platform.md, evidence/platform/;
  B=Phase2 workshop -> PROGRESS-workshop.md, evidence/workshop/;
  C=Phase3 technician -> PROGRESS-technician.md, evidence/technician/.
  Integration (this file): Phase 0, 4, 5, 6.

RESUME HERE -> Workers A/B/C running (Phases 1-3). When all three return:
merge progress files, then Phase 4 E2E-01 (integration session), Phase 5, Phase 6.

## Log
[2026-12-12] ENV MySQL 3306 listening (pid 7632); backend/apps not yet running; run-backend.ps1 launched in background (LibreTranslate first-run install may take minutes).
[2026-12-12] 0.3a API health UP (8080); LibreTranslate UP (5000). Apps built+serving: 8143/8144/8145 all HTTP 200.
[2026-12-12] E0  PASS  evidence/platform_E0_signin_1440.png + workshop_E0_signin_1440.png + technician_E0_signin_390.png  "sign-in screens render in all three apps (Playwright)"
[2026-12-12] 0.1  PASS  technician 447/447, workshop 281/281, platform 352/352 (post-TRAN.1 tree)
[2026-12-12] 0.2  PASS  npm run gate: 0 findings (baseline empty)
[2026-12-12] 0.3b PASS  API login HTTP 200 for all 4 accounts (evidence/api_login_*.json, sanitized)
[2026-12-12] WORKERS A/B/C spawned (platform/workshop/technician phases, isolated browser contexts + accounts).
[2026-12-12] INCIDENT Backend shell hit its 1800s timeout and was SIGTERM'd (~16:47 PKT); API+LibreTranslate down while workers mid-run. Restarted run-backend.ps1 (2h timeout), health UP again ~30s later. Workers notified to re-run outage-poisoned cases.
[2026-12-12] INCIDENT All three flutter run shells hit 1800s timeouts and were terminated (apps DOWN). Relaunched all three with 7200s timeouts; ports 8143/8144/8145 serving 200 again. Workers notified. Cases failed/blocked solely inside the outage windows (~16:47-17:00 PKT) will be re-run by workers or integration.
[2026-12-12] WORKER-B DONE workshop: PASS 10 / FAIL 1 / BLOCKED 4 (P0 5/7). Files: PROGRESS-workshop.md, DEFECTS-workshop.md, evidence/workshop/ (47 shots). S1 D-B3: new-job VIN+odometer secretly required (422 without; workaround fills them). BLOCKED W-JOB-05/06/07 (no submitted/published job seeded) + W-NTF-01 (no notifications ever arrive) — integration E2E will exercise review/publish/PDF after technician submission. Outage re-runs done by worker; verdicts unchanged.
[2026-12-12] WORKER-C DONE technician: PASS 27 / FAIL 1 / BLOCKED 1 (P0 13/13, D-C1 caveat). Files: PROGRESS-technician.md, DEFECTS-technician.md, evidence/technician/ (47 PNGs). S1 D-C2: offline answers never sync on reconnect (evidence PUT 415, answers stuck FAILED, server PENDING orphans) — E2E-08 expected to FAIL live; do not demo offline sync. S2 D-C1: BRK-PAD-01 save 422 (COMPONENT field never rendered; readings wiped) — avoid multi-point measurement items live. Outage re-run for T-ITEM-03 confirmed D-C1 not outage-caused. NOTE: Yaris JOB-045D7EC7 now has FAILED queued items (D-C2) — integration E2E offline step must use the NEW QA job, not Yaris.
[2026-12-12] INCIDENT-2 All 7200s-timeout shells (backend + 3 apps) expired again (~18:48 PKT); stack relaunched with 14400s timeouts, health UP, all ports serving. Integration E2E resumed mid-E2E-09 (photo sheet state preserved in browser tab).
[2026-12-12] INCIDENT-3 Stack expired a third time (backend+apps down, found on E2E-16 navigate); relaunched all with 14400s timeouts, health UP, all ports 200. Sessions survived (JWT secret unchanged).
[2026-12-12] E2E-01  P0  PASS  evidence/E2E-01_platform_dashboard_1440.png  "Dashboard loads; D-A2 Flow '0 +33' reproduced"
[2026-12-12] E2E-02  P0  PASS  evidence/E2E-02_platform_templates_1440.png  "Templates index; D-A7 counts contradiction reproduced"
[2026-12-12] E2E-03  P0  PASS  evidence/E2E-03_platform_bands_derived_1440.png  "'Brake Lines' item absent; Brake Disc Rotors bands + derived spec 0-20MM verified (draft v2 created)"
[2026-12-12] E2E-04  P1  PASS  evidence/E2E-04_workshop_jobs_1440.png  "Land Cruiser seed job absent (data changed by prior QA); jobs list verified"
[2026-12-12] E2E-05  P0  PASS  evidence/E2E-05_workshop_job_created_1440.png  "QA job JOB-099C12BF created with VIN+odometer filled (D-B3 workaround), Technician A"
[2026-12-12] E2E-06  P0  PASS  evidence/E2E-06_technician_bay_qa9001_390.png  "QA job NEXT on Bay (filter search); assignment accepted"
[2026-12-12] E2E-07  P0  PASS  evidence/E2E-07_technician_item2_evidence_390.png  "3 items saved online with photo+video evidence"
[2026-12-12] E2E-08  P0  FAIL  evidence/E2E-08_technician_sync_retry_390.png  "Offline item4 queued OK; reconnect: all 3 ops FAILED, Sync now clears evidence only, answer stuck (D-C2 reproduced)"
[2026-12-12] E2E-09  P0  PASS  evidence/E2E-09_technician_markup_saved_390.png  "Front Shocks defect: fields incl Component=Strut, 2 photos+video, markup drawn+saved, item saved"
[2026-12-12] E2E-10  P1  BLOCKED  evidence/E2E-10_technician_summary_390.png  "Summary gating verified (Sign off disabled, blockers); signature/completed on QA job unreachable (incomplete + D-C1) - chain proven by Worker C on Camry"
[2026-12-12] E2E-11  P1  PASS  evidence/E2E-11_workshop_qajob_1440.png  "Findings show technician evidence; assessed-count header wrong 0/30 (D-32); Camry approved in-session"
[2026-12-12] E2E-12  P0  PASS  evidence/E2E-12_camry_report.pdf  "Camry published; PDF generated+downloaded+verified (vehicle, 100/A, findings, evidence, hash). QA job report not ready (not submitted)"
[2026-12-12] E2E-13  P1  PASS  evidence/E2E-13_platform_audit_detail_1440.png  "Audit top entries: Job created/Assignment accepted/Job approved/Job published; detail dialog readable"
[2026-12-12] E2E-14  P1  PASS  evidence/E2E-14_platform_translation_approved_1440.png  "Approved 1 ar/content string (Pending 84->83; header stale D-A13)"
[2026-12-12] E2E-15  P1  PASS  evidence/E2E-15_platform_health_1440.png  "Health verdict: 1 Error (Translations 16080 strings), 5 Healthy"
[2026-12-12] E2E-16  P0  PASS  evidence/E2E-16_workshop_adminb_search_1440.png  "admin.b search QA-9001 -> No results (isolation holds)"
[2026-12-12] N-01  P0  FAIL  evidence/N-01_workshop_apidown_1440.png  "Backend stopped: platform sign-in error clear; workshop skeleton-forever no error; technician stale cache, no server-down error (D-34)"
[2026-12-12] N-02  P1  PASS  evidence/N-02_workshop_recovered_1440.png  "Backend restarted: all apps recover; workshop/technician sessions intact without re-login"
[2026-12-12] N-03  P1  PASS  evidence/N-03_platform_deeplink_1440.png  "Deep editor route loads directly on fresh goto"
[2026-12-12] N-04  P1  FAIL  evidence/N-04_technician_zoom200_195.png  "200% zoom: platform/workshop reflow clean; technician 195px breaks (overflow stripe, stacked KPI letters) D-33"
[2026-12-12] N-05  P1  PASS  evidence/N-05_workshop_arabic_jobs_1440.png  "Workshop Arabic RTL full flip, job refs stay LTR; platform/tech AR worker-verified"
[2026-12-12] N-06  P2  PASS  evidence/N-06_platform_clearedstorage_1440.png  "Cleared storage -> /signin redirect, no crash"
[2026-12-12] PHASE-6 PASS  evidence/ (see DEMO-SCRIPT.md)  "DEMO-SCRIPT.md written (12-min path avoiding S1 surfaces); rehearsal = Phase 4 run; verdict READY WITH CAVEATS"
[2026-12-12] MERGE PASS  RESULTS.md + DEFECTS.md  "101 matrix rows (86 PASS / 9 FAIL / 6 BLOCKED; P0 42/48); 34 defects consolidated (31 worker + D-32/D-33/D-34)"

RESUME HERE -> run complete. Verdict READY WITH CAVEATS (see DEMO-SCRIPT.md R-04). TRAN.1 committed 33bd2fdf + CI 48966102886 green earlier today.
