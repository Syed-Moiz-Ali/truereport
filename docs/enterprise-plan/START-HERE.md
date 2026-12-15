Status: DRAFT, last updated 2026-12-15

# START HERE — pre-flight before ANY coding

## 1. Preconditions (in order — from readiness-and-plan-corrections.md Part 5 §4)

| # | Do first | Card(s) | Why it gates everything |
|---|---|---|---|
| 1 | **Secrets:** env-only scripts, rotate all compromised values, purge git history | M0-01, M0-02 | Tracked literals in `run-backend.ps1`, `tools/qa/api_up.ps1`, `tools/qa/api_test_env.ps1` — rotate BEFORE purge; purge does not un-leak. **Status 2026-12-15:** M0-01 DONE and M0-02 rotation DONE (`1956a20d`); history purge DEFERRED by decision in `00-decisions.md` (2026-12-15) — purge before the repo is made public or shared outside the team |
| 2 | **Hermetic CI:** Testcontainers MySQL, `mvn verify`, all-app Flutter tests, Flyway Java-discovery proof, placeholder-secret guard tests | M0-09 (+E-04 tests) | Without it every later card is unverifiable (R-7) |
| 3 | **Legacy freeze:** deprecation markers only, zero deletions; feature-flag honesty fix | M0-10 | Stops accidental legacy removal before hybrid splits (M2-03) |

Then, in order: M0-03 (fail-fast config) → M0-04 (prometheus) → M0-05 (timezone) →
M0-06/M0-07 (forgot-password, rate limiter) → M0-08 (client guard/cleartext/iOS plist).
**M1 implementation starts only after 1–3 are merged and CI is green.**

## 2. Founder-only items with long lead times (start NOW, in parallel)

| Item | Owner | Status |
|---|---|---|
| Q01 row-count check: confirm zero prod/customer data in DB | Founder + dev | ☐ TODO |
| Accountant: UAE VAT tax-invoice rules (TRN display, numbering, retention) | Founder/accountant | ☐ TODO |
| Lawyer: Terms/Privacy/DPA/PDPL + backup-residual disclosure (M6 checklist #5) | Founder/counsel | ☐ TODO |
| Payment gateway choice + AED support verification (Q79/Q75 tiers) | Founder | ☐ TODO |
| SMS sender-ID registration (UAE) + WhatsApp Business approval | Founder | ☐ TODO (weeks) |
| Apple Developer + APNs keys; Firebase project | Founder | ☐ TODO (weeks) |
| DNS: wildcard-capable provider + `*.{domain}` records (Q86) | Founder/ops | ☐ TODO |
| Off-host backup target + encryption-key custody (Q90) | Founder/ops | ☐ TODO |
| Pricing research: competitor check vs proposed AED tiers (Q75/D4) | Founder | ☐ TODO |
| Restore owner named (who restores when founder unreachable, M6 checklist #4) | Founder | ☐ TODO |

## 3. Repo prep before card 1

- [ ] Full backup bundle of repo + env vault export (M0-02 runbook R0) — offline, never committed.
- [ ] Branch rule confirmed: `feat/<card-id>-<slug>` (see AGENT-PLAYBOOK.md).
- [x] CLAUDE.md: save the agreed draft (chat Part 4 of verification pass) to repo root — reading order depends on it. (Done 2026-12-15, M0-SYNC.)
- [ ] `git status` clean except `docs/enterprise-plan/` (plan files may be committed separately by founder decision).

## 4. First session script (paste verbatim)

> You are implementing TrueReport enterprise plan card M0-03. Read, in order:
> CLAUDE.md, docs/enterprise-plan/README.md, docs/enterprise-plan/PROGRESS.md,
> docs/enterprise-plan/M0-stabilize-secure.md (card M0-03 + §A/§E), and
> docs/enterprise-plan/logic-spec-backend.md (shared/security rows).
> Follow docs/enterprise-plan/AGENT-PLAYBOOK.md and CARD-WORKFLOW.md exactly.
> Goal of this session: M0-03 only — fail-fast prod config, no other changes.
> When done, run the card's verification steps, update PROGRESS.md, and report
> using the completion template in CARD-WORKFLOW.md. Do not edit any other card.

## 5. If a precondition or decision is missing

**STOP.** Do not improvise, do not skip ahead to a later card, do not guess
(especially: secrets, Flyway numbers, prices, legal text). Record the blocker
in PROGRESS.md (Blocked table) + open-questions.md, and ask the founder with
options + your recommendation. A stopped session with a clear blocker note is
a successful session; a guessed-around blocker is a defect.
