# M6-12 storage review - runbook (quarterly)

Recurring ops card: measure TrueReport storage growth against the pilot
sizing and decide (expand disk / archive / retention) with a recorded
baseline. Tool: `tools/ops/storage-review.mjs` (read-only).

## When to run

- **Quarterly**: next review **2027-03-18** (owner: ops/DevOps; founder until
  an ops role exists, reviewed with the backend principal).
- **Off-cycle**, immediately, when any of these trips:
  - a table > 1 GiB, or a module > 50% of database bytes;
  - the storage volume (or DB volume) is < 20% free;
  - a table grew > 25% and > 50 MiB since the previous baseline;
  - the backup target is < 30% free (18 retained sets - see the review);
  - a new data class with retention gaps lands in production.
- Before every pilot onboarding wave, and after enabling per-org retention.

## How to run

Prerequisites: the `mysql` client (`MYSQL_BIN` or on PATH), the DB credentials,
and optionally the storage root path.

Connection env names (values never committed): `DB_URL`, `DB_USER`,
`DB_PASSWORD`, `MYSQL_BIN`, `STORAGE_DIR`.

```powershell
# dev machine - load the gitignored server/.env.local silently, then run
foreach ($line in Get-Content server/.env.local) {
  $t = $line.Trim()
  if ($t -eq '' -or $t.StartsWith('#')) { continue }
  if ($t -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') { Set-Item "Env:$($Matches[1])" $Matches[2].Trim() }
}
$env:DB_URL = 'jdbc:mysql://127.0.0.1:3306/truereport'
$env:DB_USER = 'truereport'
$env:STORAGE_DIR = 'server/.truereport-storage'
node tools/ops/storage-review.mjs
```

```bash
# server host - export DB_URL / DB_USER / DB_PASSWORD / STORAGE_DIR first
node tools/ops/storage-review.mjs --storage-dir /app/.truereport-storage
```

Outputs:

- markdown on stdout (paste into `STORAGE-SIZING-REVIEW.md`);
- `docs/qa/m6-12/storage-baseline-YYYY-MM-DD.json` - the baseline history. The
  next run auto-detects the newest earlier file and prints top growth tables.
  **Never delete a baseline.**

Useful options: `--dry-run` (print only), `--previous FILE`, `--json`,
`--top N`, `--schema NAME`, `--self-test` (fixture check, no DB).

## What a tripped threshold means

| Symptom | First action |
|---|---|
| evidence/storage growth | Confirm per-org retention is set; expand the data disk before the backup target |
| audit growth | Archive decision with founder/legal (never delete audit) |
| one table dominating | Check the projection notes: retention class, payload compression, archive |
| backup target filling | Prune off-host copies per the 14d+4w policy; never keep the storage tar on the API host |

Record the decision (expand / archive / retention change) in the review
document, file a card if code changes are needed, then close the cycle.

## Self-check

`node tools/ops/storage-review.mjs --self-test` must print
`self-test: PASS (56/56 fixture checks)`. `npm run gate` includes a gate that
keeps the tool, this runbook and the baseline JSON wired together.
