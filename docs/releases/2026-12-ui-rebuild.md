# UI rebuild release notes — 2026-12

Merge commit: `4032c0678935c6165c0efac01b17ee403f977443`
("Merge UI rebuild: platform admin (Control Room), workshop admin
(Bench), technician (Torque)"), parents `9cdf27ef` (pre-merge
`main`) and `1ea2b652` (branch tip, tagged `pre-ui-rebuild-merge`).
The merged range contains 186 commits: 183 rebuild commits plus the
three RELEASE.1 commits (workshop golden fix, gate baseline, CI
gaps). App versions were left unchanged by this release
(technician `0.2.0+1`, workshop `0.2.0+1`, platform `0.1.0+1`).

Pre-merge gate record: `2026-12-pre-merge-gate.md`.

## What landed, per app

### Platform admin — Control Room (waves W0–W11.1)

- W0 harness/baseline/dead-code cleanup; W1 Control Room kit and
  adaptive shell; W2 dashboard (counts traced to served data).
- W3 workshops index/form/record; W4a–W4g checklist workspace:
  categories, item create/edit, issue fields, evidence rules,
  measurement bands, option sets (catalog-backed parameters).
- W5 platform templates; W6 document types and config health.
- W7a languages registry; W7b translation review desk; W7c
  translation jobs and safety; W8a profile hub; W8b audit log.
- W9 sweep/handover; W10 closed the translation backlog for
  referenced keys (224 COPY rows, `_knownGaps` emptied); W11
  localized remaining ES/FR/AR copy; W11.1 closed structural copy
  gaps. 44 missing UI message keys were restored along the way.

### Workshop admin — Bench (waves W1–W11)

- W1–W8: shell, overview, jobs/dispatch, job setup, review,
  publish, report/delivery, staff, notifications, settings.
- W9a templates index/version view; W9b template builder.
- W10 settings, notifications, archive cleanup; W11 final sweep,
  evidence and handover. VIN/year/odometer made optional on job
  setup.

### Technician — Torque (waves T0–T8)

- T0 audit/harness/Torque freeze; T1 Torque kit, shell, sign-in;
  T1.1 family palette re-freeze (shared with the other two apps).
- T2/T2.5 bay board; T2.5.1 count integrity (header counts derive
  from the rendered list); T3/T3.1 job board.
- T4 item assessment; T4b evidence pipeline; T5 review flow
  (summary/signature/completed, served score shown beside the
  grade state — served data is never hidden); T6 sync + conflicts
  (both outcomes now actually apply: two additive offline-store
  methods, engine-tested); T7 profile/language/inbox
  (absolute-only times in rows); T8 final sweep — Pit kit deleted,
  one kit and one design language remain.

## Defects closed by this release

- Technician conflict resolution: the old "Use server" action
  resolved conflicts without applying anything; both outcomes now
  write through the store (T6).
- Count disagreements between screens (hero vs receipt grades,
  header counts vs rows) — single derivations/sources (T2.5.1/T5,
  platform W2, workshop counts).
- 44 missing platform UI message keys restored; platform
  translation backlog for referenced keys closed (W10/W11).
- Workshop notifications goldens drifted daily (literal ISO
  fixtures feeding relative-time buckets) — fixtures are now
  now-relative with a bucket margin, plus a guard test
  (`f41b5a37`).
- Repo gates were red on pre-existing debt identical on `main`;
  they are now a shrink-only baseline ratchet (`11e0b600`) —
  new findings fail, existing ones can only shrink.
- CI only tested the technician app and skipped server tests;
  CI now runs all three suites, `mvn -B test`, and a
  golden-reproducibility step (`1ea2b652`).

## Cross-cutting guards now in force

- `flutter analyze --fatal-infos` clean across the workspace.
- Real-font DPR-1.0 goldens at phone/tablet/desktop sizes, RTL
  and 200% text scale; reproducibility enforced in CI
  (`--update-goldens` + `git diff --exit-code` must be empty).
- Bundle parity: every referenced key exists in all four
  languages (en/ar/es/fr) per app; identical-to-English debt is
  frozen in exact-set guards, not hidden.
- Hygiene ratchets per app (palette-only colours, no raw
  strings, file-size caps, no Material chrome in feature code),
  allowlists shrink-only.
- Repo gate ratchet against `tools/gate_baseline.json`
  (41 findings / 40 keys baselined; proven to fail on a new
  offending literal and pass again once removed).

## Post-merge verification (merged `main`, local run)

| Check | Result |
| --- | --- |
| `npm run gate` | PASS — 41 current, 0 new vs baseline |
| `flutter analyze --fatal-infos` (client) | PASS — no issues |
| Technician suite | 447/447 |
| Workshop suite | 281/281 (280 + relative-fixture guard) |
| Platform suite | 351/351 |
| Server `mvn -B test` | 129 run, 0 failures, 4 skipped |
| i18n bundles | 16/16 JSON files parse (4 apps × 4 languages) |

## Known gaps (deliberate, tracked in the app handovers)

- Platform: ~17 unreferenced EN keys absent from ar/es/fr;
  legacy-stratum identical-to-English values outside the closed
  set; 18 audit action codes render humanized until
  `audit.action.*` keys land; glossary endpoint has no UI;
  reference-transitions screen is routed but the feature is
  parked. No dark mode, by design.
- Technician (Torque): no vehicle photo is served for list
  tiles (branded placeholder is the honest state); bay number,
  shift hours, estimates, last-synced timestamps and any
  signature GET are not served and therefore not shown;
  ~30 audit/action codes render through the humanized fallback;
  ES/FR/AR translation debt is frozen by exact-set parity
  guards. Light-only, markup-viewport letterbox excepted.
- Workshop (Bench): `packages/design_system` was left untouched
  and still carries shell widgets the workshop app no longer
  uses — retained deliberately to avoid cross-app risk
  (`docs/redesign/workshop/HANDOFF.md`).
- Repo gate baseline debt (18 literals, 11 label/tone maps,
  12 code arrays) is baselined, not fixed; shrink it when
  touching those files.

## Rollback

See `2026-12-rollback.md`. In short: before push,
`git reset --hard pre-ui-rebuild-merge` drops only the merge
commit; `git reset --hard 9cdf27ef` returns to pre-rebuild
`main`. After push, `git revert -m 1 4032c067`. Code rollback
does **not** undo applied Flyway migrations — read the rollback
doc's migration table before deciding.

## Release

Versions bumped for this release (RELEASE.2, no behaviour change):

- technician_app: `0.2.0+1` → `0.3.0+1`
- workshop_admin_app: `0.2.0+1` → `0.3.0+1`
- platform_admin_app: `0.1.0+1` → `0.2.0+1`

Merge commit `4032c067`, pre-merge tag `pre-ui-rebuild-merge`,
release tag `v0.3.0`. Final CI run on the merged release:
`48934618298` (Flutter analyze, Java build and Secret scan all
green; see `2026-12-pre-merge-gate.md`).


## Certification addendum (CERT.1) — tag `v0.4.0-certified`

The 2026-12 audit (AUDIT.1 + AUDIT.2 under `docs/qa/audit-2026-12/`) is formally closed at tag `v0.4.0-certified`. Verdict: **CERTIFIED** (see `docs/qa/audit-2026-12/audit2/EXECUTIVE.md`).

Closed by audit fix waves (each pinned by tests and live DB-asserted re-runs — `FIX1-VERIFY.md`, `FIX2-VERIFY.md`, `FIX3-VERIFY.md` under `docs/qa/audit-2026-12/audit2/`):

- FIX.1: secrets rotation to gitignored env with key-ring decrypt (`1956a20d`); first-save lost-update shut via unique constraint + conflict recording (`d8fa5165`); backfill empty-scope 400 (`d25bbf9f`); deactivation reason + disabled sign-in/token guards (`eaf6ebec`); German demoted to SETUP behind go-live gate (`0a5cb1bd`).
- FIX.2: second platform admin + completable maker-checker approval (`2c949c2c`); global OpenAPI error contract + public `/r/*` surface (`0873c487`); error/retry surfaces (`4c991155`); pycache untracked + per-run CI service credentials (`9c085ffe`, `e9ccd4ce`).
- FIX.3: offline evidence drain (415 root cause + transactional/resumable drain) (`ac89da76`); evidence rules honor published minimums (`c70dbc26`); one multipart error envelope (`b48e24cd`); aggregated publish blockers + persisted create-time translations (`4834862e`); 410 for revoked public links (`20087e51`).

Certification gates on pre-certification HEAD `d9b97cb6`: `mvn -B test` 154 run / 0 failures (4 skipped); Flutter technician 450, workshop 281, platform 360 — all passed; `npm run gate` PASS (0 findings); bundle parity 8/8 PASS. CI run `49088077136` green on the same HEAD.

## FIX.4 addendum (2026-12-13)

Post-certification UX residuals closed (each pinned by tests and live DB-asserted re-runs — `audit2/FIX4-VERIFY.md`):

- Approvals inbox + template diff (`0ff186c0`); delivery readiness + allowlist surfacing (`c9abd248`); per-string translation generation in the readiness dialog (`6013473c`); technician field-level conflict diff (`9af036a9`); full-suite test determinism (`23215901`).

FIX.4 gates on HEAD `23215901`: `mvn -B test` 157 run / 0 failures (4 skipped); Flutter technician 455, workshop 286, platform 373 — all passed; `npm run gate` PASS (0 findings); bundle parity 8/8 PASS.

### Known UX backlog

The only remaining items are UX/deferred (tracked live in `docs/qa/audit-2026-12/audit2/GAPS.md`):

| Item | IMP | State |
|---|---|---|
| Approvals inbox with ageing + template diff viewer | IMP-09 (residual) | **Done (FIX.4 `0ff186c0`)** — filter, submitter info, version diff, self-approval disabled in UI |
| Delivery allowlist + channel readiness in settings/send sheet | IMP-47 | **Done (FIX.4 `c9abd248`)** — readiness endpoint (counts only), Settings card, send-sheet blocking banner; sends still 403 in dev config by design |
| Readiness drawer with per-string Generate/Write | IMP-03 (residual) | **Done (FIX.4 `6013473c`)** — per-string generate endpoint (pending-review only, audited, idempotent) + dialog Generate/Write rows |
| Offline conflict field-diff polish | IMP-25 (residual) | **Done (FIX.4 `9af036a9`)** — labelled field diff with band verdicts, per-language notes, humanized unknowns, header count |
