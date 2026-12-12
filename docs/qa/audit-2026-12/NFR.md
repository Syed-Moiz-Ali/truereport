# NFR — performance (Q6)

Server-side timings from audit_lib call() (includes client overhead on localhost; 10 runs each). Flag threshold 500ms per brief.

| Endpoint | p50 ms | p95 ms | Max ms | Codes | Resp bytes |
|---|---|---|---|---|---|
| platform workshops list | 11.0 | 17 | 30 | [200] | 679 |
| platform items list | 142.0 | 173 | 185 | [200] | 77802 |
| platform dashboard | 27.0 | 42 | 109 | [200] | 3746 |
| config health | 223.5 | 249 | 270 | [200] | 1924 |
| audit recent | 28.0 | 44 | 54 | [200] | 24401 |
| workshop jobs size=10 | 31.0 | 37 | 47 | [200] | 9911 |
| workshop jobs size=50 | 28.0 | 34 | 37 | [200] | 9911 |
| workshop jobs size=100 | 17.0 | 31 | 34 | [200] | 9912 |
| workshop dashboard | 23.5 | 48 | 50 | [200] | 3834 |
| tech jobs list | 51.5 | 59 | 113 | [200] | 3394 |
| workshop available templates | 17.0 | 32 | 32 | [200] | 232 |
| i18n languages | 3.0 | 4 | 5 | [200] | 700 |
| workshop report pdf job1 | 11 | - | - | - | times=[21, 11, 8] |

Hygiene scan over 817 Q2 cases: {'stack_trace_like': 0, 'sql_like': 6, 'password_like': 0, 'jwt_like': 0, 'public_token_like': 1}

SQL query counting (N+1): BLOCKED in this run — enabling SQL logging requires restart/config change on the shared dev stack; not performed (tester-only, no product config change). Indirect evidence: mvn test log line "Published job list SQL questions: one row=8, twenty rows=8" (constant query count vs rows) suggests no N+1 on that path (see Q7).

Perf notes: nothing over 500ms p95. Slowest: config-health (249ms, computes translation backlog), platform items list (173ms but **77.8 KB unpaginated full list** — size param not offered; will grow linearly). Workshop jobs size=10/50/100 return identical byte counts (9.9 KB) — dataset small (39 jobs), pagination respected server-side in shape. PDF timing line is invalid (409 after link revoke in Q6 script) — superseded by FULLFLOW PDF generation evidence.

## Accessibility (sampled, Q3/Q4)

- Keyboard: Tab from platform Workshops search reaches nav with **visible focus ring** (evidence/Q3/platform_keyboard_focus_1440.png). Full tab-order/Escape/Enter sweep NOT RUN.
- Icon buttons (bell, help, filter, overflow) rely on icon-only affordances; screen-reader names not verified with a screen reader this wave — NOT RUN (recorded, not claimed).
- Target sizes: tech bottom-nav and primary buttons visually ≥44px at 390px; platform 390px range control clips (“30D” cut) and items tabs clip horizontally (A-FF-14).
- Status chips: colour + text label both present (Published/Active/Disabled) — not colour-only.

## i18n

- Technician EN→FR: partial (several strings stay English: “Done today”, “4 unread”, “Bay” header) — evidence/Q3 tech bay FR screenshot in FULLFLOW P3.9 set.
- EN→AR: full RTL flip on profile/bay/board (FULLFLOW E12 + Q3 tech_bay_1024 Arabic); numbers/dates remain Western digits with Arabic month names.
- Platform translation desk deep link ?lang=ar selects Arabic queue while app chrome stays EN (by design, screenshot FULLFLOW P1.8).
- Content strings: category Arabic never served (D-FF-05); item Arabic label served from snapshot after desk approval (E12).

## Resilience

- API abort (route interception): platform Workshops skeleton forever, no error/retry (NOT RUN screenshot Q3 platform_workshops_apierror) — still-open D-34 family.
- Server-down mid-flow + recovery: FULLFLOW N-01/N-02 (platform sign-in error clear; workshop/tech stale-cache behaviours) — stands, not re-executed.
- Double-click submit: NOT RUN this wave (idempotency replay verified for tech-create via Q5 instead).
- Slow network throttle / browser-back-during-save: NOT RUN.

## Offline

- Sync screen (Arabic): counts 0 queued / 0 failed / 0 conflicts, “Sync now” present (FULLFLOW/Q3).
- Known D-C2 (offline evidence sync never drains) and D-FF-11/E21 (stale sync mutation applied, conflicts table empty in DB): **still open**; not re-executed online-only in AUDIT.1 except E21 corroboration via platform_sync_conflicts = 0 rows (Q7).
