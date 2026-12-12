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
