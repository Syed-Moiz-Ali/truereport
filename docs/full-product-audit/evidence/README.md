# Evidence directory

This folder holds reproducible evidence for the full product audit (2026-12-20, HEAD `d844a814`).

## What is here

- Commands and outputs recorded inline in `../18-TEST-COVERAGE-AND-EVIDENCE.md` and `../PROGRESS.md` (git state, `npm run gate` PASS, `mvn -DskipTests compile` PASS, repository inventory figures).

## What will be added when the audit resumes

| File | Source |
|---|---|
| `gate-output.txt` | `npm run gate` |
| `mvn-compile.txt` | `mvn -B -DskipTests compile` |
| `mvn-verify.txt` | `mvn -B verify` against MySQL 8.4 |
| `flutter-<app>-test.txt` | Three app suites |
| `flow-01…14-<trace>.zip` / screenshots | Playwright traces on staging |
| `offline-stress/*.md` | Crash/restart/suspension scenarios |
| `security/*.md` | Internal probes (never a substitute for a pen test) |

## Rules

- Do not store secrets, tokens or real customer PII here; redact.
- Every claim in the audit documents must point to an item in this directory or to a file:line in source.
