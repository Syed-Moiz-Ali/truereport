#!/usr/bin/env bash
# M6-02: restore drill - restore a backup into an isolated schema and
# validate it against the source database. Run quarterly (and before a
# release that changes the schema); the pilot acceptance is RTO <= 4h.
# See deploy/BACKUP-RESTORE.md for the recorded procedure.
#
#   deploy/backup/restore-drill.sh [--file <backup>] [--keep]
#
# The drill NEVER touches the application schema: it only creates and drops
# schemas named truereport_drill_<UTC stamp>_<hex>. BACKUP_ENCRYPTION_KEY is
# required (never printed); database access is configured like backup.sh.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=backup-lib.sh
. "$SCRIPT_DIR/backup-lib.sh"

usage() {
  cat <<'EOF'
Usage: restore-drill.sh [--file <backup>] [--keep]

Decrypts a backup (default: the newest DB backup in BACKUP_DIR), restores
it into an isolated schema on the configured MySQL server, compares the
per-table row counts with the source database and measures the elapsed time
against RTO_MAX_HOURS (default 4). The schema is dropped afterwards unless
--keep is given.

Environment: BACKUP_DIR, BACKUP_ENCRYPTION_KEY (required), DB_NAME,
COMPOSE_FILE, MYSQL_HOST/MYSQL_PORT/MYSQL_USER/MYSQL_PASSWORD,
DRILL_KEY_TABLES (default "workshops users platform_jobs"), RTO_MAX_HOURS.
EOF
}

BACKUP_FILE=""
KEEP=false
while [ $# -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --file)
      [ $# -ge 2 ] || die "--file needs a path"
      BACKUP_FILE="$2"
      shift
      ;;
    --keep) KEEP=true ;;
    *) die "unknown argument: $1 (see --help)" ;;
  esac
  shift
done

BACKUP_DIR="${BACKUP_DIR:-/var/backups/truereport}"
WORK=""
SCHEMA=""
CREATED=false

cleanup() {
  if [ "$CREATED" = true ] && [ "$KEEP" != true ] && is_safe_schema_name "$SCHEMA"; then
    log "drill: dropping $SCHEMA"
    db_server_exec "DROP DATABASE IF EXISTS \`$SCHEMA\`" || log "WARN: could not drop $SCHEMA"
  fi
  [ -n "$WORK" ] && rm -rf "$WORK"
  return 0
}
trap cleanup EXIT

validate_restore() { # <schema> <workdir>
  local schema="$1" work="$2" table count source_ok=true
  if ! db_table_counts "$DB_NAME" >"$work/source.counts" 2>"$work/source.err"; then
    source_ok=false
    log "WARN: source database '$DB_NAME' not readable - validating the restore on its own"
  fi
  db_table_counts "$schema" >"$work/restore.counts"
  [ -s "$work/restore.counts" ] || die "restored schema has no tables"
  if [ "$source_ok" = true ]; then
    compare_table_counts "$work/source.counts" "$work/restore.counts" ||
      die "restore validation failed: restored row counts differ from the source"
  fi
  for table in ${DRILL_KEY_TABLES:-workshops users platform_jobs}; do
    count=$(awk -v t="$table" '$1 == t { print $2; exit }' "$work/restore.counts")
    [ -n "$count" ] || die "key table '$table' missing after restore"
    if [ "$table" != "platform_jobs" ] && [ "$count" -eq 0 ]; then
      die "key table '$table' is empty after restore"
    fi
    log "drill: $table rows=$count"
  done
}

main() {
  require_env BACKUP_ENCRYPTION_KEY
  local file started elapsed rto_hours age
  file="${BACKUP_FILE:-}"
  if [ -z "$file" ]; then
    file=$(latest_db_backup "$BACKUP_DIR")
  fi
  [ -n "$file" ] && [ -f "$file" ] ||
    die "no database backup found (set BACKUP_DIR or pass --file)"

  age=$(backup_age_hours "$BACKUP_DIR")
  if [ -n "$age" ] && [ "$age" -gt 36 ]; then
    log "WARN: last successful backup was ${age}h ago (>36h) - alert per M6-02 rule"
  fi

  WORK=$(mktemp -d "${TMPDIR:-/tmp}/truereport-drill.XXXXXX")
  log "drill: verifying $(basename -- "$file")"
  checksum_verify "$file" || die "checksum verification failed"
  decrypt_file "$file" "$WORK/db.sql.gz"
  gzip -t "$WORK/db.sql.gz"
  gzip -dc "$WORK/db.sql.gz" >"$WORK/db.sql"

  SCHEMA=$(drill_schema_name)
  is_safe_schema_name "$SCHEMA" || die "generated schema name failed the safety check"
  started=$(date +%s)
  log "drill: creating isolated schema $SCHEMA"
  db_server_exec "CREATE DATABASE \`$SCHEMA\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
  CREATED=true
  log "drill: restoring into $SCHEMA"
  db_restore "$SCHEMA" <"$WORK/db.sql"
  log "drill: validating restored data"
  validate_restore "$SCHEMA" "$WORK"

  elapsed=$(($(date +%s) - started))
  rto_hours="${RTO_MAX_HOURS:-4}"
  if [ "$elapsed" -gt $((rto_hours * 3600)) ]; then
    die "restore drill took ${elapsed}s, over the RTO of ${rto_hours}h"
  fi
  log "drill: PASS in ${elapsed}s (RTO ${rto_hours}h) - $(basename -- "$file")"
  if [ "$KEEP" = true ]; then
    log "drill: kept $SCHEMA for inspection"
  fi
}

main "$@"
