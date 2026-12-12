# EXECUTIVE — AUDIT.1 verdict

## Verdict: SOUND CORE, READY WITH CAVEATS

The transactional core (auth, tenant isolation, job lifecycle, assessments/evidence, publish/public links, gates/tests, DB invariants, performance) held up under 800+ executed API cases and full UI flows. What blocks a clean bill: (1) platform template approval is unreachable in a single-admin deployment (D-FF-02, carried from FULLFLOW), (2) the OpenAPI contract documents **zero** error responses, and (3) live dev secrets are committed in `run-backend.ps1` (A-FF-10). None of these corrupt data today; all three should be fixed before treating the spec/dev stack as production-truth.

## Coverage

| Surface | Denominator | Executed | Notes |
|---|---|---|---|
| API operations | 252 documented (+7 public /r undocumented) | 817 cases (anon/wrong-role/unknown/malformed/happy-GET/bad-pagination) + FULLFLOW mutating happy paths | Happy-path GET 108 ops; mutating happy via FULLFLOW evidence (no mass-create in Q2) |
| Roles | anon, platform, workshopA, workshopB, techA (+techB in FULLFLOW) | 5 roles executed (Q2/Q5) | 0 wrong-role leaks after design review |
| Screens | ~20 main routes | 18 route/viewport captures (1440 + 390/1024 sampled) | Deep-link hard-load on every captured route; several states NOT RUN (see UI-RESULTS) |
| Data | 92 flyway migrations | Invariants 12 checks PASS; replay BLOCKED (DB privilege) | Hash/count corroborations in DATA.md |
| Baselines | gate, 3× flutter, mvn | gate PASS 0; workshop 281/281; tech 447/447; platform 349+3 parity FAIL (A-FF-12); mvn PASS | — |

## Top 10 findings by risk

1. **A-FF-10 [S1]** Committed live secrets in run-backend.ps1:4–8 — rotate + untrack. (S)
2. **D-FF-02 [S1]** Platform template approval unreachable (single-admin maker-checker, no second-admin creation). (M: seed/second-admin path or break-glass)
3. **A-FF-03 [S2]** Empty-body backfill enqueues 11,551 translation jobs. (S)
4. **A-FF-02 [S2]** OpenAPI documents no errors/per-op security (252 ops, only 200/204). (M)
5. **D-FF-11 [S2]** Sync stale mutation applied silently; conflicts table empty (E21). (M)
6. **D-FF-03 [S2]** Evidence rules: minVideos forced ≥1 regardless of published rule. (S)
7. **A-FF-04 [S2]** guide-images malformed → 500 non-standard envelope. (S)
8. **A-FF-05 [S2]** Deactivate/disable accept empty reason. (S)
9. **D-FF-05/D-FF-04 [S2]** Translation authoring at create-time dropped + publish gate drip-feed. (M)
10. **D-FF-01 [S2]** Disabled-workshop admins can still sign in. (S)

## Remediation plan

**Before release (days):** rotate + untrack run-backend secrets (A-FF-10); decide single-admin template approval (seed second platform admin or documented break-glass) (D-FF-02); require explicit backfill scope (A-FF-03); standardise guide-images validation/error envelope (A-FF-04); require deactivate reasons (A-FF-05); fix disabled-workshop sign-in (D-FF-01).

**Next sprint (1–2 weeks):** document error responses + /r/* endpoints in OpenAPI (A-FF-01/02); honour minVideos rules (D-FF-03); publish-gate returns all missing groups at once (D-FF-04); persist create-time translations (D-FF-05); sync conflict detection on stale baseVersion (D-FF-11); pre-submission review counts (D-FF-07); dedupe i18n bundle fetch (A-FF-11); stop runtime rewriting tracked i18n resources (A-FF-12).

**Backlog:** unknown-id standardisation (A-FF-06), paged-notifications bounds (A-FF-07), duplicate chips + 390px clipping (A-FF-08/09), audit search by reference (D-FF-08), doc auto-code (D-FF-09), category retire after item retire (D-FF-10), localhost public URL config (D-FF-12), board item tap (D-FF-13), dead-code candidates from zero-importer scan (verify conditional imports first), TODO(phase6) legacy-jobs replacement.

## Enterprise improvements backlog

See **IMPROVEMENTS.md** (same folder): 40 scoped improvements (IMP-01…40) by module with exact files, plus §9 API/UI gap register (GAP-A1…A18, GAP-U1…U13) describing each gap, its file, impact, and the enterprise look-and-feel of the fix.

## If it shipped tomorrow — fix these three first

1. **Rotate/untrack the committed JWT + encryption secrets** — cheapest security win, prevents forged dev tokens.
2. **Unblock template approval** (second platform admin seeding path) — otherwise platform publishing is demo-only.
3. **Guard the empty-body mass actions** (backfill scope + deactivate reason) — one malformed request currently enqueues 11.5k jobs or disables a workshop.
