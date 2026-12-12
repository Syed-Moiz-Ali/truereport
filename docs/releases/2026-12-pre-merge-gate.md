# Pre-merge gate — UI rebuild (2026-12) — updated RELEASE.1

Source branch: `chore/project-cleanup` (183 commits + RELEASE.1 fixes
ahead of `main`; `main` is an ancestor — clean merge expected).
Tag `before-ui-reset` exists.

**History of this document:** the first run (RELEASE) STOPPED at A2/A5
(see "First run" below). RELEASE.1 fixed the workshop golden drift
(commit 1) and converted the repo gates into a shrink-only ratchet
(commit 2), after which the full gate re-ran green (C1) and the
release proceeded to the CI-gap commit, tag, and merge.

## First run (RELEASE) — why it stopped

- A2 `npm run gate` RED (exit 1): literals 18, label/tone maps 11,
  code arrays 12. **Identical finding set on `main`** (41 = 41,
  zero delta by file+text) — pre-existing debt, not a regression.
- A5 workshop suite RED: 274 passed, 6 notifications-golden pixel
  diffs — root cause: hardcoded ISO fixtures feeding `wsRelativeTime`
  day buckets, drifting daily.
- Everything else green (analyze, technician 447, platform 351,
  server 129/0, bundles, reproducibility for technician+platform).

## RELEASE.1 changes

### Commit 1 — `fix(workshop): time-stable relative-time goldens`
Sweep (all three apps, shots feeding relative labels):
- **Would drift / fixed:** `workshop/.../notifications_shots_test.dart`
  (visible `wsRelativeTime` rows) — fixtures now `_isoAgo(Duration)`
  relative to `DateTime.now().toUtc()` with a +2h margin past the day
  boundary (`4d+2h` ⇒ always "4d"), ordering preserved.
- **Checked safe, unchanged:** workshop publish (relative fields
  null), report (`finalizedAt`/`nextAttemptAt` empty; others
  absolute), builder + templates (relative only inside tooltips;
  displayed absolute; `updatedAt` empty), review (absolute only);
  platform dashboard (clock-pinned fixtures, no ISO literals in
  dashboard shots; profile_shots absolute); technician (absolute
  labels everywhere; inbox rows already absolute since T7).
- Only the 6 workshop notifications goldens regenerated; whole
  workshop suite 281/281 twice in plain mode (280 + new guard).
- New guard `relative_fixture_guard_test.dart`: fails if any
  non-allowlisted workshop `*_shots_test.dart` contains a literal
  ISO date; allowlist documents the five verified-absolute files.

### Commit 2 — `chore(gates): baseline the repo gates (shrink-only)`
- Each of `gate_no_literals.js`, `gate_no_status_switch.js`,
  `gate_no_code_arrays.js` gained `--json` mode emitting
  `[{gate, file, line, text}]` (human output unchanged by default).
- `tools/gate_all.js` now runs all three with `--json`, keys each
  finding as `gate|file|sha256(normalized text)[0:16]` (line numbers
  excluded), and compares against `tools/gate_baseline.json`:
  exits 1 **only** on findings not in the baseline, prints them with
  file:line; resolved findings are reported as a count.
- `--update-baseline` rewrites the baseline and prints a loud banner.
  Current baseline: **41 findings / 40 unique keys** (literals 18,
  status-switch 11, code-arrays 12), identical in count and set to
  pre-ratchet `main` — merging cannot regress it.
- Proven both directions: green on branch; temporary offending
  literal → gate failed naming `zz_gate_probe.dart:1`, removed →
  green again. `npm run gate` exits 0 here and (post-merge tree ≡
  branch tree) on merged `main`.

## Re-run (C1) — all green

| Gate | Result |
| --- | --- |
| A1 tree clean | PASS (only this doc + RELEASE.1 commits) |
| A2 `npm run gate` | **PASS** — ratchet: 41 current, baseline 40 keys, 0 new |
| A3 `flutter pub get` (client) | PASS |
| A4 `flutter analyze --fatal-infos` (workspace) | PASS — no issues |
| A5 technician | **447/447** |
| A5 workshop | **281/281** (280 + relative-fixture guard) |
| A5 platform | **351/351** |
| A6 reproducibility | PASS all apps: `--update-goldens` → `git status` empty; plain re-run green. Workshop notifications now stable across days by construction |
| A7 server `mvn -B test` | **129 run, 0 failures, 4 skipped — BUILD SUCCESS** |
| A8 bundles | PASS — 18 files parse (technician 1692/1678/1433/1431, platform 1379/1371/1362/1362, workshop 1502×4, common 162×4) |
| A9 failures dirs | PASS — ignored (`client/**/test/**/failures/`), 0 on disk |

## Decision

Gate green. Proceeded to: CI-gap commit (all-three-apps suites,
`mvn -B test`, golden-reproducibility step) → tag
`pre-ui-rebuild-merge` → `--no-ff` merge → post-merge re-verify →
push + CI watch. Post-merge verification numbers are appended by
the merge report; the gate doc above stands as the pre-merge record.

## Post-merge verification (merged `main` @ `4032c067`)

Merge was clean (`ort`, no conflicts; the only hiccup was a
Windows-locked readonly file during the branch switch, resolved
before merging — no content impact). Re-run on merged `main`:

| Check | Result |
| --- | --- |
| A2 `npm run gate` | PASS — ratchet green, 0 new |
| A4 `flutter analyze --fatal-infos` | PASS — no issues |
| A5 technician | **447/447** |
| A5 workshop | **281/281** |
| A5 platform | **351/351** |
| A7 server `mvn -B test` | **129 run, 0 failures, 4 skipped — BUILD SUCCESS** |
| A8 bundles | PASS — 16/16 i18n JSON files parse |

A6 golden reproducibility was proven pre-merge on the identical
tree (plain suite runs above also compare against committed
goldens); CI now enforces `--update-goldens` + clean diff on
every push. Release notes: `2026-12-ui-rebuild.md`; rollback:
`2026-12-rollback.md`.

### CI on merged `main` (environment parity, found post-merge)

First CI runs were red for runner-environment reasons only —
local gates above were all green throughout:

- Goldens are rendered on Windows; Linux runners rasterized
  differently (115 technician pixel diffs). Flutter job now runs
  on `windows-latest` with SDK 3.47.9 installed via pwsh download
  (bash setup actions need `unzip`, absent on the runner PATH).
- Sync shots rendered `toLocal()` clock labels from UTC fixtures
  (11:20 PKT dev vs 06:20 UTC CI) — fixtures are now local-time.
- Server tests need MySQL at `localhost:3306`; CI now provides a
  MySQL 8.4 service, grants SUPER / binlog trust (Flyway V6
  triggers fail with error 1419 otherwise), boots the app once
  under the dev profile to seed dev data (ApplicationRunners
  never execute under `@SpringBootTest`), and installs `ffmpeg`
  for evidence tests.

Final CI run `48933635853` (at `0da2a5ef`): **Flutter analyze ✓
(all suites + golden reproducibility), Java build ✓ (Maven test
on a fresh seeded database), Secret scan ✓.**

## GATE.1 — baseline burned to zero (2026-12)

The 41 baselined findings are resolved; `tools/gate_baseline.json`
findings list is empty and the ratchet is strict again (any new
finding fails `npm run gate`; proven both directions — see the
GATE.1 report). Resolution per gate: literals → 4 new platform
keys (`shortcut.ctrlK`, `legacyStandard`, `legacyUnitPickFromList`,
`legacyToolPickFromList`, all four bundles + COPY.md) and 11
`gate-allow: literal` markers on debug-log/MIME/idempotency lines;
the three finding-note labels already existed as keys and their
duplicate English fallbacks were removed. Status-switch → labels
were already served and sync labels already keyed; the 11 tone
cases (4 switches) carry `gate-allow: behaviour` markers. Code
arrays → evidence-type and input-type choices derive from served
`enumsProvider` records (input-type keeps a marked loading
fallback); the remaining 10 arrays carry `gate-allow: codes`
markers with reasons. One genuinely-wrong
string corrected with approval: double-encoded em-dash mojibake
(`â€"`) in the two legacy-picker pills and the `⌘K` glyph now
render as proper `—`/`⌘` (one golden regenerated:
`item_edit_basics_legacy.png`).
