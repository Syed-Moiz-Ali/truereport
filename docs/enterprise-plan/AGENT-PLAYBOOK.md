Status: DRAFT, last updated 2026-12-10

# AGENT PLAYBOOK — rules for every session

## a. Reading order (every session, no exceptions)

1. `CLAUDE.md` (repo root) — project map, hard rules, decisions summary.
2. `docs/enterprise-plan/README.md` — folder purpose + file map.
3. `docs/enterprise-plan/PROGRESS.md` — current focus, next card, blockers.
4. **ONLY** the module file for your card (e.g. `M1-organisation-tenancy.md`)
   **and** the one logic-spec file for your app/module
   (`logic-spec-technician-app.md` | `logic-spec-workshop-admin-app.md` |
   `logic-spec-platform-admin-app.md` | `logic-spec-backend.md`).
5. As needed: `00-decisions.md`, `issue-register.md` (your card's issues),
   `open-questions.md` (items blocking your card).

**Never rely on chat history.** If it isn't in a file, it isn't decided.

## b. Picking the next card

- From PROGRESS.md: first card (in build order) whose **Depends on** are all
  DONE and whose Status is TODO. One card per session. If your assigned card's
  dependencies aren't DONE, stop and report (see CARD-WORKFLOW blocked report).
- Precondition cards M0-01/M0-02/M0-09/M0-10 come before everything (START-HERE §1).

## c. Branches, commits, migrations

- Branch: `feat/<card-id-lowercase>-<slug>` e.g. `feat/m1-03-jwt-v2-select`.
- Commits: `<card-id>: <imperative summary>` (e.g. `M1-03: add oid/scope claims with dual-accept`).
  One concern per commit; card-sized PRs; never mix cards in one PR.
- **Flyway:** check max version first (`ls server/src/main/resources/db/migration`
  sorted) and take max+1. **Never edit an applied migration.** V159-clash rule:
  M0's `password_reset_tokens` and M1's first migration both proposed V159 —
  whoever merges first owns V159; the other renumbers to next free. Sequence in
  specs (M0 V159; M1 V160–V166; M2 V167–V169; M3 V170–V173; M4 V174; M5 V175–V179;
  M6 V180+; M7 V182) is a *proposal*, the repo's actual max is truth.
- Expand → backfill → enforce for every schema change; forward-only (rollback = restore).

## d. Hard rules

1. **Additive API changes only** under `/api/v1` (old clients must not break; R-2).
2. **Tenant scoping always:** branch data via active (oid, wid); org data via oid;
   platform via PLATFORM_* role. Never trust client-supplied org/workshop ids.
3. **No secrets in code** — env vars only (names in docs, values never printed/committed).
4. **NO 2FA work** (founder decision 2026-12-10): no enrol/verify/recovery UI,
   no TOTP enforcement; dormant server code untouched.
5. **Card scope is a cage:** obey each module's "Explicitly not in Mx" list
   (e.g. M2: no billing logic; M3: no branding; M4: no billing changes).
6. **Stop and ask** when: evidence (file:line) no longer matches code, a decision
   is open (open-questions.md), or the card seems wrong-sized. Blocked > guessed.

## e. Surprises protocol

If reality differs from the spec (moved code, different behaviour, missing file):
1. Verify by reading the actual code; capture file:line of the difference.
2. Do **not** improvise a fix or silently adapt the design.
3. Add/adjust the issue in `issue-register.md` + a line in `open-questions.md`.
4. Stop the session with a blocked/scope-change report (CARD-WORKFLOW templates).
5. Resume only after founder/architect resolution is recorded in the files.

## Hard rule added 2026-12-16 (founder): identifiers are backend-generated

Never ask users to type technical ids/codes/slugs/version numbers. Use existing generators
(UuidV7, reference allocators, version sequences). Keep request DTOs accepting optional legacy
code fields until all clients stop sending them; never regenerate existing codes.
See 00-decisions.md "Automatic identifier and code generation" for the inventory.
