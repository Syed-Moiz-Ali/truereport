# CONCURRENCY — two-session edits, version conflicts, idempotency (Wave D)

Evidence: evidence/audit2/D-cases.jsonl, B-cases-part3*.jsonl, B-cases-part3d/e.jsonl.

## Two-session direct-save race (NEW finding A2-NEW-01)

Setup: AUDIT concurrency job (TPL-30), ENG-OIL-01 with photo+video evidence. Two independent tech.a sessions (separate logins) save the same item with `baseVersion=0`:

- Session 1 (D-CONC-02): 200, NO_ISSUE/100, serverRevision=1.
- Session 2 (D-CONC-03): **200 applied**, ATTENTION/50 overwritten, serverRevision=2. DB final = session 2's value. **First write silently lost — no 409.**

Mechanism (derived from three observations): the direct PUT checks `baseVersion == assessment.version`. A first save creates the assessment at version=0 (no increment), so a second writer also presenting baseVersion=0 still matches and applies. Once version ≥1, stale writers correctly get 409 (B-TEC-10B restore attempt → 409 SYNC_CONFLICT).

## Sync-path conflict (D-FF-11 refined)

- FULLFLOW E21: sync mutation baseVersion=0 over serverRevision=1 (version=0) → **applied**, no conflict row. Same create-vs-create window.
- AUDIT.2 B-TEC-09B: sync mutation baseVersion=0 over serverRevision=2/version=1 → **conflict recorded** (platform_sync_conflicts row OPEN), server value preserved, complete blocked with SYNC_CONFLICT blockers. Resolution `POST …/resolve {resolution: USE_SERVER}` → 200, both open conflicts RESOLVED in DB, blockers cleared, complete then succeeded (B-CONF-06…11).
- Verdict: conflict machinery works **after** the first update; the create-vs-create window (both writers at baseVersion=0) still loses updates silently in both PUT and sync paths. D-FF-11 stays open with refined repro (see FINDINGS A2-NEW-01).

## Idempotency replay

- Create technician twice, same Idempotency-Key → same userId, DB users matching email = 1 (B-ST-01/02, post-hoc verified).
- Create job twice, same key → same job id (D-DBL-01 PASS).
- Delivery send without key → 400 "Required header 'Idempotency-Key' is not present" (D-DEL-04 run1); with key → 403 recipient-allowlist (environment config, B-DEL-05 in D2 run: "Real recipients are disabled; only configured test recipients are allowed").

## Version conflicts elsewhere

- Assign with stale/wrong version → 409 (B-JOBA-ASSIGN-STALE, also state guard JOB_NOT_ASSIGNABLE on approved jobs).
- Template publish/approve state machine → 409 maker-checker (B-TPL-05).
- Item publish translation gate → 409 with issues (B-ITM loop).
