# FIX.1 verification — re-run evidence (2026-12-13)

Stack relaunched via `run-backend.ps1` (loads gitignored `server/.env.local`) + apps 8143/8144/8145; `/actuator/health` UP; all apps HTTP 200.

| Fix | Commit | Pinned tests | Live re-run (fix_verify.py) |
|---|---|---|---|
| A-FF-10 secrets | `1956a20d` | SecretCipherTest (ring decrypt/encrypt/tamper), PiiSearchTest | V-SECRETS-01/02/03 PASS: boot on rotated secrets, PII customer names decrypt, legacy Camry public link decrypts via ring and page renders 200 |
| A2-NEW-01 lost update | `d8fa5165` | TechnicianAssessmentCreateRaceTest (2 concurrent creates: one 200/one 409, DB rows=1, winner payload; stale sync → conflict row, winner preserved), TechnicianConflictResolveTest (expectations updated to version 1/2) | V-RACE-01 PASS: `uq_platform_assessment_item` UNIQUE confirmed (NON_UNIQUE=0) |
| A-FF-03 backfill guard | `d25bbf9f` | ContentBackfillGuardTest (empty/blank scope → 400 BACKFILL_SCOPE_REQUIRED; language-scoped and type-scoped dry-runs pass) | V-BACKFILL-01 PASS `{}`→400; V-BACKFILL-02 scoped dry-run 200 (projected enqueued=4) |
| A-FF-05 + D-FF-01 deactivate/sign-in | `eaf6ebec` | WorkshopDisabledAccessTest (empty reason 400 + DB ACTIVE; reasoned disable + audit row; existing token 401; sign-in 403 WORKSHOP_DISABLED; reactivate restores) | V-DEACT-01…05 PASS (same assertions against live stack, DB-verified) |
| A2-NEW-03 German gate | `0a5cb1bd` | LanguageGoLiveGateTest (DB SETUP, picker exclusion, create→SETUP, go-live blocked for he+de) | V-DE-01/02/03 PASS: live codes=[en,es,fr,ar], DB de=SETUP inactive, go-live de → 409 readiness gate |

Full suites: `mvn -B test` **142 run / 0 failures** (env from .env.local), flutter **447 + 281 + 352 all passed**, `npm run gate` PASS 0. Evidence: evidence/audit2/FIX1-verify.json (fix_verify.py output), surefire reports in server/target (CI artifacts).

Rotation notes (A-FF-10): DB password rotated in MySQL (old value rejected, verified); JWT secret rotated (all sessions invalidated — accepted); encryption approach = key ring (PII: v1=old decrypt, v2=new active, values carry key id; SecretCipher: decrypt tries active then previous, encrypts active only; customer-identity HMACs deliberately stay on the previous root so existing identity tokens/search stay stable — identity-root reindex deferred). Old secret values remain in git history but are revoked/dead; filter-repo purge NOT performed (needs explicit approval).
