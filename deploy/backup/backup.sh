#!/usr/bin/env bash
# M6-02: nightly encrypted logical backup of the TrueReport database
# (optionally the evidence storage volume), with retention and an
# off-host copy hook. See deploy/BACKUP-RESTORE.md for the runbook.
#
#   deploy/backup/backup.sh [--dry-run]
#
# Configuration is environment-only; names and defaults are listed in
# deploy/backup/backup.env.example. BACKUP_ENCRYPTION_KEY is required for a
# real run (never for --dry-run/--help) and is never printed.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=backup-lib.sh
. "$SCRIPT_DIR/backup-lib.sh"

usage() {
  cat <<'EOF'
Usage: backup.sh [--dry-run]

Creates one timestamped backup set under BACKUP_DIR (default
/var/backups/truereport):
  truereport-<UTC stamp>.sql.gz.enc              gzipped mysqldump, encrypted
  truereport-<UTC stamp>.sql.gz.enc.sha256       corruption checksum
  truereport-<UTC stamp>-storage.tar.gz.enc      evidence volume (STORAGE_BACKUP=api)
Then copies to BACKUP_TARGET (if set), prunes old backups (14 daily +
4 weekly by default) and records .last-success.

Environment (see backup.env.example):
  BACKUP_DIR, BACKUP_ENCRYPTION_KEY (required), BACKUP_TARGET,
  BACKUP_RETENTION_DAYS (14), BACKUP_WEEKLY_RETENTION_DAYS (28),
  DB_NAME (truereport), COMPOSE_FILE,
  MYSQL_HOST/MYSQL_PORT/MYSQL_USER/MYSQL_PASSWORD (direct mode; otherwise
  `docker compose exec db` is used),
  STORAGE_BACKUP=off|api (default off; api tars the evidence volume from
  the running api container).

--dry-run prints the planned steps without touching the database, the
filesystem or any secret.
EOF
}

DRY_RUN=false
for arg in "$@"; do
  case "$arg" in
    -h | --help)
      usage
      exit 0
      ;;
    --dry-run) DRY_RUN=true ;;
    *) die "unknown argument: $arg (see --help)" ;;
  esac
done

BACKUP_DIR="${BACKUP_DIR:-/var/backups/truereport}"
STORAGE_BACKUP="${STORAGE_BACKUP:-off}"

dry_run_plan() {
  local stamp
  stamp=$(backup_stamp)
  log "DRY RUN: dump database '$DB_NAME' ($(use_direct_mysql && echo "direct $MYSQL_HOST" || echo "docker compose db"))"
  log "DRY RUN: gzip -> $BACKUP_DIR/$(backup_file_name "$stamp" db)"
  log "DRY RUN: encrypt with openssl enc (key from BACKUP_ENCRYPTION_KEY), write .sha256"
  if [ "$STORAGE_BACKUP" = "api" ]; then
    log "DRY RUN: tar evidence volume from the api container -> $(backup_file_name "$stamp" storage)"
  fi
  log "DRY RUN: copy to BACKUP_TARGET='${BACKUP_TARGET:-<unset: local only>}'"
  log "DRY RUN: prune older than ${BACKUP_RETENTION_DAYS:-14}d + ${BACKUP_WEEKLY_RETENTION_DAYS:-28}d weekly"
  log "DRY RUN: no database, file or secret was touched"
}

encrypt_and_publish() { # <plain gz file> <encrypted destination>
  local plain="$1" destination="$2"
  encrypt_file "$plain" "$destination.part"
  mv -- "$destination.part" "$destination"
  checksum_write "$destination"
  upload_backup "$destination"
}

main() {
  if [ "$DRY_RUN" = true ]; then
    dry_run_plan
    return 0
  fi
  require_env BACKUP_ENCRYPTION_KEY
  command -v openssl >/dev/null 2>&1 || die "openssl is required (enc -pbkdf2)"
  command -v gzip >/dev/null 2>&1 || die "gzip is required"

  local stamp work db_file storage_file
  stamp=$(backup_stamp)
  work=$(mktemp -d "${TMPDIR:-/tmp}/truereport-backup.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  mkdir -p "$BACKUP_DIR"

  db_file="$BACKUP_DIR/$(backup_file_name "$stamp" db)"
  log "backup: dumping $DB_NAME"
  db_dump | gzip -c >"$work/db.sql.gz"
  gzip -t "$work/db.sql.gz"
  encrypt_and_publish "$work/db.sql.gz" "$db_file"
  log "backup: wrote $(basename -- "$db_file")"

  if [ "$STORAGE_BACKUP" = "api" ]; then
    storage_file="$BACKUP_DIR/$(backup_file_name "$stamp" storage)"
    log "backup: archiving evidence storage volume"
    _compose exec -T api tar -C /app/.truereport-storage -czf - . >"$work/storage.tar.gz"
    gzip -t "$work/storage.tar.gz"
    encrypt_and_publish "$work/storage.tar.gz" "$storage_file"
    log "backup: wrote $(basename -- "$storage_file")"
  fi

  prune_backups "$BACKUP_DIR"
  mark_backup_success "$BACKUP_DIR"
  log "backup: OK"
}

main "$@"
