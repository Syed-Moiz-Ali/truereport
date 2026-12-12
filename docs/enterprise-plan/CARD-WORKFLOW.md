Status: DRAFT, last updated 2026-12-10

# CARD WORKFLOW — 8-step lifecycle for every task card

## Steps

1. **READ** — card text + every file it names under "Read first", plus the
   logic-spec for your app/module. Note any evidence (file:line) that no longer matches.
2. **PLAN** — write the plan block (template below) before coding. Confirm it fits
   the card's scope ("explicitly not in" respected). If not, stop (blocked report).
3. **TESTS FIRST** — only where the card/module §L says tests-first
   (guards, money, tenant isolation, meters): write failing tests, run, confirm red.
4. **IMPLEMENT** — smallest change that satisfies the card; one concern per commit;
   additive API/migration discipline (AGENT-PLAYBOOK §d).
5. **VERIFY** — run VERIFICATION-GUIDE.md standard checks + the card's module extras.
   Paste real outputs into the verification report. No "should work".
6. **REVIEW** — self-review against: card definition-of-done, module §N acceptance,
   §G business rules touched, authz matrix, no secrets, no out-of-scope files (`git status`).
7. **CLOSE** — update PROGRESS.md (status, branch, dates, verified-by, notes),
   issue-register statuses, open-questions (close or add), README module status if a gate passed.
8. **HAND OFF** — completion report (template below) in chat + PROGRESS.md session log entry.

## Templates

### Plan block (post before coding)
```
CARD: <ID> — <title>
READ: <files actually read, with the key lines confirmed>
FILES TO TOUCH: <exact list, all inside card scope: yes/no evidence>
DEPENDENCIES: <cards this needs DONE — verified in PROGRESS.md: yes/no>
RISKS/UNKNOWNS: <open-questions that touch this card, or "none">
MIGRATION: <none | V<n> expand/backfill/enforce summary>
```

### Verification report (attach to completion)
```
CARD: <ID>
COMMANDS RUN (exact, with results):
- <command> → <pass/fail + key output lines>
TESTS ADDED/RUN: <names + counts>
GOLDENS: <changed list / none> — diffs reviewed per-screen: <yes/no>
GIT STATUS: <only intended files?>
KNOWN LIMITATIONS: <honest list or "none">
```

### Completion report (end of session)
```
CARD: <ID> — DONE / BLOCKED (circle one)
FILES CHANGED: <paths>
COMMITS: <branch + hashes>
VERIFIED BY: <commands/tests from verification report>
PROGRESS.md UPDATED: yes (status, dates, evidence links)
ISSUES/QUESTIONS ADDED: <IDs or "none">
NEXT CARD PER PROGRESS.md: <ID>
```

### Blocked report
```
CARD: <ID> — BLOCKED
WHAT'S MISSING/WRONG: <evidence file:line or missing decision Q-ID>
WHAT I TRIED (reads only): <list>
OPTIONS: (a) … (b) … — my recommendation: …
NEEDS: <founder decision / external item / dependency card>
PROGRESS.md STATUS SET TO BLOCKED: yes
```

### Scope change request
```
CARD: <ID> — SCOPE CHANGE NEEDED
SPEC SAYS: <quote + file:line>
CODE SHOWS: <quote + file:line>
PROPOSED CHANGE: <exact delta>
IMPACT: <other cards/modules, migrations, tests>
PROCESSING: no code written on this part until recorded in the plan files
```

## Definition of Done (per card, all must hold)

- [ ] Card steps implemented; nothing outside card scope touched
- [ ] Verification report commands pass with pasted output
- [ ] Module §N items touched by this card are checked off with evidence
- [ ] PROGRESS.md updated (status DONE, dates, branch, verified-by)
- [ ] Issues closed/opened in register + open-questions as needed
- [ ] Handoff report posted; session log entry written

## Definition of Blocked

Any of: precondition missing, decision open (Q-ID), evidence mismatch with code,
dependency not DONE, external lead-time item (approvals/credentials) not ready.
Blocked cards get a blocked report and PROGRESS.md status BLOCKED with the
waiting-on note — never partial-guessed work.
