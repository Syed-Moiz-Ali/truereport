Status: DRAFT, last updated 2026-12-10

# SESSION PROMPTS — ready to paste

Replace `<...>` placeholders. Each prompt assumes AGENT-PLAYBOOK.md compliance.

## Start next card
```
Start the next card per docs/enterprise-plan/PROGRESS.md: first TODO card whose
dependencies are DONE. Read CLAUDE.md, README.md, PROGRESS.md, then ONLY the
module file + logic-spec for that card. Follow AGENT-PLAYBOOK.md + CARD-WORKFLOW.md.
Post your plan block before coding. One card this session.
```

## Start specific card <ID>
```
Start card <ID> from docs/enterprise-plan/PROGRESS.md. Verify its dependencies
are DONE; if not, stop with a blocked report. Read CLAUDE.md, README.md,
PROGRESS.md, the module file for <ID>, and the matching logic-spec file.
Follow AGENT-PLAYBOOK.md + CARD-WORKFLOW.md. Post your plan block first.
```

## Resume interrupted card <ID>
```
Resume card <ID>. Read PROGRESS.md (its row + session log), the branch
feat/<card-id>-<slug> diff so far, and the module file. State what was done,
what remains per the card's steps, then continue from the next step.
Do not redo verified steps. Update PROGRESS.md status to IN PROGRESS.
```

## Verify and close card <ID>
```
Verify and close card <ID>. Run every standard check in VERIFICATION-GUIDE.md §a
plus the module extras in §b for its module. Paste real outputs. Review the diff
against the card's definition of done and the module's §N acceptance items.
If all pass: update PROGRESS.md (DONE + evidence), issue-register, and post the
completion report. If anything fails: blocked report, no partial close.
```

## Review a card someone else finished (independent reviewer)
```
Independently review card <ID>'s branch diff against its module file.
Check: scope (nothing outside the card), tenant scoping, additive API,
migration discipline, tests actually assert the §G rules, no secrets,
goldens reviewed not bulk-accepted. Report findings by severity with
file:line. Do not fix anything yourself unless asked.
```

## Weekly status report
```
Read docs/enterprise-plan/PROGRESS.md only (plus recent git log). Summarise:
done this week, in-progress, blocked (with waiting-on), next 3 cards,
risks from issue-register.md (top open severities), and founder decisions
needed (from open-questions.md items assigned to Founder). No code changes.
```

## Re-verify plan against code (drift check)
```
Drift-check the plan: pick the module file for <MODULE>. For each file:line
citation in its §A that you can check quickly, verify it still matches the code.
Report CONFIRMED / CORRECTED / NOT VERIFIABLE per claim with fresh file:line.
Append discrepancies to issue-register.md + open-questions.md. No code changes.
```
