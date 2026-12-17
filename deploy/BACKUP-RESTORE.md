# Backup and restore (M6-02)

Nightly encrypted database backups with retention and an off-host copy hook,
plus a timed restore drill. Scripts live in [`backup/`](backup/); the pilot
acceptance is **RPO 24h / RTO 4h** (a timed restore drill within 4 hours).

| Item | Where |
|---|---|
| Backup script | `deploy/backup/backup.sh` |
| Restore drill | `deploy/backup/restore-drill.sh` |
| Shared helpers | `deploy/backup/backup-lib.sh` |
| Configuration template | `deploy/backup/backup.env.example` |
| Java drill test | `server/src/test/java/com/truereport/ops/BackupRestoreDrillTest.java` |
| Crypto / script unit tests | `server/src/test/java/com/truereport/ops/BackupCryptoTest.java`, `BackupScriptsTest.java` |

## 1. What is backed up

- The `truereport` MySQL database as a logical dump
  (`mysqldump --single-transaction --quick --routines --triggers --events
  --no-tablespaces`), read either through `docker compose exec db` (default)
  or a host MySQL client (`MYSQL_HOST` set).
- The evidence storage volume, optionally (`STORAGE_BACKUP=api`): a tar of
  `/app/.truereport-storage` from the running api container, encrypted like
  the dump. Production should enable it - evidence files are as important as
  the rows.

Not backed up (by design): secrets in `deploy/.env` / `server/.env.local`
(they belong in the ops vault), proxy certificates (re-issuable), and
LibreTranslate models (re-downloadable).

## 2. Artifacts and retention

```
truereport-20261218-023000.sql.gz.enc            encrypted database dump
truereport-20261218-023000.sql.gz.enc.sha256     corruption checksum
truereport-20261218-023000-storage.tar.gz.enc    evidence volume (if enabled)
.last-success                                    UTC timestamp of the last good run
```

Retention keeps, per artifact kind, every backup younger than
`BACKUP_RETENTION_DAYS` (14) plus the newest backup of each ISO week for
`BACKUP_WEEKLY_RETENTION_DAYS` more days (28 = 4 weekly points): **14 daily +
4 weekly**. The newest backup of a kind is never deleted. Pruning only touches
the local `BACKUP_DIR`; off-host retention is a bucket lifecycle policy or an
rclone cleanup (below).

## 3. Encryption and key custody (Q90)

`openssl enc -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 -salt` with
`BACKUP_ENCRYPTION_KEY` from the environment. The key never appears on a
command line (openssl reads it via `env:`), in a file name, or in a log line.

- `openssl enc` is not an AEAD mode: the `.sha256` sidecar detects
  corruption, not tampering. The restore drill re-validates the data.
- **Custody is a founder/ops decision (Q90):** the key lives in the ops
  vault/password manager, and the off-host target is named by the founder.
  Losing the key loses every backup; leaking it + the backups leaks the data.
- Rotation: decrypt with the old key, re-encrypt with the new one (or keep
  the old key for as long as old backups exist). Record the key id/date in
  the vault, never in the repo.

## 4. Configuration

Copy `backup/backup.env.example` to a host-only file (for example
`/etc/truereport/backup.env`, `chmod 600`) and fill it. Main names:

| Variable | Default | Meaning |
|---|---|---|
| `BACKUP_DIR` | `/var/backups/truereport` | local backup location |
| `BACKUP_ENCRYPTION_KEY` | - (required) | encryption passphrase |
| `BACKUP_TARGET` | unset | off-host copy: a directory or `rclone:<remote>:<path>` |
| `BACKUP_RETENTION_DAYS` | `14` | daily window |
| `BACKUP_WEEKLY_RETENTION_DAYS` | `28` | weekly window after the daily one |
| `STORAGE_BACKUP` | `off` | `api` also archives the evidence volume |
| `DB_NAME` | `truereport` | database to dump |
| `COMPOSE_FILE` | `deploy/docker-compose.yml` | stack used by `docker compose exec` |
| `MYSQL_HOST` / `MYSQL_PORT` / `MYSQL_USER` / `MYSQL_PASSWORD` | unset / `3306` / `truereport` / - | direct client mode when `MYSQL_HOST` is set |
| `RTO_MAX_HOURS` | `4` | restore drill limit |
| `DRILL_KEY_TABLES` | `workshops users platform_jobs` | tables the drill must find |

Secrets are env-only (repo rule 1): the filled file is gitignored/outside the
repo and never committed.

## 5. Running

```bash
# plan only - needs no key, database or filesystem
deploy/backup/backup.sh --dry-run

# one backup (cron/systemd run this)
deploy/backup/backup.sh

# restore drill against the newest backup
deploy/backup/restore-drill.sh
```

Both scripts exit non-zero on the first failure (dump, gzip, encrypt,
checksum, upload, restore, count mismatch). Logs go to stderr with UTC
timestamps; redirect them to a file in the scheduler.

## 6. Scheduling

Linux cron (nightly 02:30):

```cron
30 2 * * * . /etc/truereport/backup.env; /opt/truereport/deploy/backup/backup.sh >> /var/log/truereport-backup.log 2>&1
```

systemd timer (preferred - `Persistent=true` catches missed runs):

```ini
# /etc/systemd/system/truereport-backup.service
[Unit]
Description=TrueReport encrypted database backup
[Service]
Type=oneshot
EnvironmentFile=/etc/truereport/backup.env
ExecStart=/opt/truereport/deploy/backup/backup.sh
```

```ini
# /etc/systemd/system/truereport-backup.timer
[Unit]
Description=Nightly TrueReport backup
[Timer]
OnCalendar=*-*-* 02:30:00
Persistent=true
RandomizedDelaySec=300
[Install]
WantedBy=timers.target
```

`systemctl enable --now truereport-backup.timer`.

Windows (dev/ops workstation only - production runs on Linux): create a
Task Scheduler job, daily 02:30, "run whether the user is logged on or not",
program `C:\Program Files\Git\bin\bash.exe`, arguments
`-lc 'set -a; source /c/ops/backup.env; set +a; /c/repo/deploy/backup/backup.sh'`.
No native PowerShell backup script is shipped; the scripts are bash (Git
Bash, WSL or Linux).

## 7. Off-host copy

`BACKUP_TARGET` is the mechanism; the actual destination is Q90 ops config.

```bash
# mounted NAS / synced folder
BACKUP_TARGET=/mnt/backup/truereport

# any rclone remote (S3, B2, SFTP...) - credentials live in rclone's config
BACKUP_TARGET=rclone:s3-truereport:truereport-backups/prod
```

`rclone` is only needed when that scheme is used. Configure it once with
`rclone config` on the host. Keep an off-host lifecycle rule matching the
local retention (for example an S3 lifecycle expiry of 42 days) or prune
manually. Remember the Q90 rule: one copy on the same disk is not a backup.

## 8. Monitoring

Every successful run writes `$BACKUP_DIR/.last-success`. The spec rule is
"missing > 36h -> alert"; wire it into the M6-07 alerting, for example a
textfile-collector cron:

```bash
marker=${BACKUP_DIR:-/var/backups/truereport}/.last-success
[ -f "$marker" ] && [ -n "$(find "$marker" -mmin +2160)" ] && echo "ALERT: last backup older than 36h"
```

`restore-drill.sh` also warns when the marker is older than 36 hours.

## 9. Restore drill (quarterly, timed, RTO <= 4h)

The drill restores a backup into an **isolated schema** (`truereport_drill_<UTC
stamp>_<hex>`), never the application schema, and validates it:

1. `.sha256` checksum verified.
2. Decrypted and `gzip -t` checked.
3. Restored into a fresh schema on the configured server.
4. Per-table row counts compared with the source database (every base table)
   and the key tables must exist (users/workshops non-empty).
5. Elapsed time checked against `RTO_MAX_HOURS` (4h) and recorded.
6. The drill schema is dropped (`--keep` keeps it for inspection).

```bash
. /etc/truereport/backup.env
deploy/backup/restore-drill.sh            # newest backup
deploy/backup/restore-drill.sh --file /var/backups/truereport/truereport-20261201-023000.sql.gz.enc
```

For a fully isolated drill (recommended at least once a year) point
`MYSQL_HOST`/`MYSQL_PASSWORD` at a scratch MySQL server and restore there.

Record every drill (keep it with the release evidence, e.g.
`docs/qa/backup-drills/`):

| Date | Operator | Backup file | Key tables (users/workshops/jobs) | Elapsed | RTO 4h | Schema dropped | Notes |
|---|---|---|---|---|---|---|---|
| | | | | | pass/fail | | |

The same drill runs as a JUnit test (`BackupRestoreDrillTest`) on CI when
Docker is available: it dumps the seeded hermetic MySQL, encrypts/decrypts
with the exact OpenSSL parameters, restores into an isolated schema and
requires all table counts to match. Without Docker it assumption-skips with
a clear message. No new CI workflow is needed - it runs in the existing Java
job.

## 10. Real restore runbook (disaster)

1. **Stop writes:** `docker compose stop api` (leave `db` up).
2. **Safety dump first:** run `backup.sh` (even a broken database is worth
   keeping before a restore).
3. **Pick and verify:** newest file in `BACKUP_DIR`; check its `.sha256`.
4. **Prove it in isolation:** `restore-drill.sh --file <backup>` - only
   restore over production once the drill passes.
5. **Restore the database** (the dump contains `DROP TABLE IF EXISTS`, so it
   replaces the schema content):
   ```bash
   openssl enc -d -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 \
     -pass env:BACKUP_ENCRYPTION_KEY -in <backup>.sql.gz.enc |
     gzip -dc | docker compose exec -T db \
       sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql truereport'
   ```
6. **Restore evidence storage** (if `STORAGE_BACKUP=api` was used):
   ```bash
   docker compose stop api
   openssl enc -d -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 \
     -pass env:BACKUP_ENCRYPTION_KEY -in <backup>-storage.tar.gz.enc |
     gzip -dc | docker run --rm -i -v truereport_truereport-storage:/data \
       alpine tar -C /data -xf -
   ```
   (Volume name from `docker volume ls`; the compose project prefixes it.)
7. **Start and smoke:** `docker compose start api`, then `/actuator/health`,
   sign-in, job list, evidence download, public report link.
8. **Rollback:** if the restore is wrong, restore the step-2 safety dump the
   same way - keep it until the smoke test passes.

## 11. Risks and limits

- RPO is 24h: up to one day of data can be lost. Binary-log point-in-time
  recovery is not part of this card.
- `openssl enc` has no authentication tag (corruption is caught by the
  checksum; a deliberate tamper is caught by restore validation only).
- Deleted-org data persists in backups until rotation expiry (M6-09 §G.5
  Terms disclosure).
- The evidence-volume branch is a plain tar pipe; it is not exercised by CI.
- Off-host destination and key custody are Q90 founder/ops items; the
  scripts ship the mechanism with both configurable.
- The `docker compose` path reads the root password from the db container's
  own environment; it is never placed on the host command line.
