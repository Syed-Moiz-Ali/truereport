#!/usr/bin/env bash
# Shared helpers for the TrueReport backup / restore-drill scripts (M6-02).
#
# Sourced by backup.sh and restore-drill.sh; never executed directly.
# Configuration is environment-only (names and defaults in
# deploy/backup/backup.env.example and deploy/BACKUP-RESTORE.md). Secrets
# (BACKUP_ENCRYPTION_KEY, MYSQL_PASSWORD) are read from the environment and
# never placed on a command line, in a file name, or in a log line.
#
# Requires: bash, gzip, openssl >= 1.1.1 (enc -pbkdf2), sha256sum or shasum,
# find, date; a MySQL client path either as host tools (MYSQL_HOST set) or via
# `docker compose exec db` (the deploy stack).

# Directory of this library, resolved from the sourced file, not the cwd.
BACKUP_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-$BACKUP_LIB_DIR/../docker-compose.yml}"
DB_NAME="${DB_NAME:-truereport}"

# --- logging ---------------------------------------------------------------

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >&2; }

die() {
  log "ERROR: $*"
  exit 1
}

require_env() { # <NAME>
  local name="$1"
  [ -n "${!name:-}" ] || die "required environment variable $name is not set"
}

# --- naming ----------------------------------------------------------------

backup_stamp() { date -u +%Y%m%d-%H%M%S; }

# backup_file_name <stamp> <db|storage>
backup_file_name() {
  case "$2" in
    db) printf 'truereport-%s.sql.gz.enc\n' "$1" ;;
    storage) printf 'truereport-%s-storage.tar.gz.enc\n' "$1" ;;
    *) die "unknown backup kind: $2" ;;
  esac
}

latest_db_backup() { # <dir>
  find "$1" -maxdepth 1 -type f -name 'truereport-*.sql.gz.enc' 2>/dev/null | sort | tail -n 1
}

latest_storage_backup() { # <dir>
  find "$1" -maxdepth 1 -type f -name 'truereport-*-storage.tar.gz.enc' 2>/dev/null | sort | tail -n 1
}

# Drill schemas are fixed-shape names only: nothing else is ever dropped.
is_safe_schema_name() { # <name>
  printf '%s' "$1" | grep -Eq '^truereport_drill_[0-9]{8}_[0-9]{6}_[a-f0-9]{6}$'
}

drill_schema_name() {
  printf 'truereport_drill_%s_%s\n' "$(date -u +%Y%m%d_%H%M%S)" "$(hex_suffix)"
}

hex_suffix() {
  if [ -r /dev/urandom ]; then
    od -An -N3 -tx1 /dev/urandom | tr -d ' \n'
  else
    printf '%06x' $(((RANDOM << 15 | RANDOM) & 0xffffff))
  fi
}

require_safe_db_name() { # <name>
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9_]+$' ||
    die "unsafe database name (letters, digits and underscore only)"
}

# --- encryption ------------------------------------------------------------
#
# AES-256-CBC with PBKDF2 (HMAC-SHA256, 10000 iterations) and a random 8-byte
# salt in the OpenSSL "Salted__" container. Parameters are pinned so the Java
# drill test (BackupCrypto) reproduces the exact format. `openssl enc` has no
# AEAD, so a .sha256 sidecar detects corruption; it is not a MAC, which is why
# the restore drill also validates the restored data.

encrypt_file() { # <in> <out>
  require_env BACKUP_ENCRYPTION_KEY
  openssl enc -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 -salt \
    -pass env:BACKUP_ENCRYPTION_KEY -in "$1" -out "$2"
}

decrypt_file() { # <in> <out>
  require_env BACKUP_ENCRYPTION_KEY
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 10000 -md sha256 \
    -pass env:BACKUP_ENCRYPTION_KEY -in "$1" -out "$2"
}

# --- checksums -------------------------------------------------------------

_sha256() { # <file> -> hex digest on stdout
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

checksum_write() { # <file> -> writes <file>.sha256 beside it
  local dir base
  dir=$(dirname -- "$1")
  base=$(basename -- "$1")
  printf '%s  %s\n' "$(_sha256 "$1")" "$base" >"$dir/$base.sha256"
}

checksum_verify() { # <file>; a missing sidecar is only a warning
  local file="$1" sidecar="$1.sha256" expected actual
  if [ ! -f "$sidecar" ]; then
    log "WARN: no checksum sidecar for $(basename -- "$file") - cannot detect corruption"
    return 0
  fi
  expected=$(awk '{print $1}' "$sidecar")
  actual=$(_sha256 "$file")
  if [ "$expected" != "$actual" ]; then
    log "CHECKSUM MISMATCH: $(basename -- "$file")"
    return 1
  fi
}

# --- retention -------------------------------------------------------------
#
# Keep every backup younger than BACKUP_RETENTION_DAYS (14) and, for
# BACKUP_WEEKLY_RETENTION_DAYS more days (28 = 4 weekly points), the newest
# backup of each ISO week. The newest backup of each kind is never deleted.
# PRUNE_NOW_EPOCH exists only so tests can pin "now".

prune_backups() { # <dir>
  local dir="$1"
  local daily="${BACKUP_RETENTION_DAYS:-14}"
  local weekly="${BACKUP_WEEKLY_RETENTION_DAYS:-28}"
  [ -d "$dir" ] || return 0
  prune_backup_kind "$dir" 'truereport-*.sql.gz.enc' "$daily" "$weekly"
  prune_backup_kind "$dir" 'truereport-*-storage.tar.gz.enc' "$daily" "$weekly"
}

prune_backup_kind() { # <dir> <glob> <daily-days> <weekly-days>
  local dir="$1" glob="$2" daily="$3" weekly="$4"
  local now files newest f mtime age week kept_weeks=""
  now="${PRUNE_NOW_EPOCH:-$(date +%s)}"
  files=$(find "$dir" -maxdepth 1 -type f -name "$glob" 2>/dev/null | sort -r)
  [ -n "$files" ] || return 0
  newest=$(printf '%s\n' "$files" | head -n 1)
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ "$f" = "$newest" ] && continue
    mtime=$(file_mtime "$f")
    age=$(((now - mtime) / 86400))
    if [ "$age" -le "$daily" ]; then
      continue
    fi
    if [ "$age" -le $((daily + weekly)) ]; then
      week=$(iso_week "$mtime") || week=""
      if [ -n "$week" ]; then
        case " $kept_weeks " in
          *" $week "*) ;; # older backup of a week that already has a survivor
          *)
            kept_weeks="$kept_weeks $week"
            continue
            ;;
        esac
      fi
    fi
    log "prune: removing $(basename -- "$f")"
    rm -f -- "$f" "$f.sha256"
  done <<<"$files"
}

file_mtime() { # <file> -> epoch seconds
  stat -c %Y "$1" 2>/dev/null ||
    stat -f %m "$1" 2>/dev/null ||
    date -r "$1" +%s
}

iso_week() { # <epoch> -> ISO year-week
  date -d "@$1" +%G-%V 2>/dev/null || date -r "$1" +%G-%V
}

# --- off-host copy ---------------------------------------------------------
#
# Q90 (off-host target + key custody) is founder/ops configuration. This is
# the mechanism: a plain directory (mounted NAS, synced folder) or any rclone
# remote (S3, B2, SFTP...). Credentials live in rclone's own config or the
# mount, never in this repo.

upload_backup() { # <file>
  local file="$1" target="${BACKUP_TARGET:-}"
  if [ -z "$target" ]; then
    log "BACKUP_TARGET not set - keeping the local copy only"
    return 0
  fi
  upload_backup_file "$file" "$target"
  [ -f "$file.sha256" ] && upload_backup_file "$file.sha256" "$target"
  return 0
}

upload_backup_file() { # <file> <target>
  local file="$1" target="$2"
  case "$target" in
    rclone:*)
      command -v rclone >/dev/null 2>&1 || die "BACKUP_TARGET needs rclone on PATH"
      rclone copy --checksum "$file" "${target#rclone:}"
      ;;
    s3:*)
      die "s3:// goes through rclone (set BACKUP_TARGET=rclone:<remote>:<bucket>/<prefix>); the aws CLI is not a dependency"
      ;;
    *)
      mkdir -p -- "$target"
      cp -f -- "$file" "$target/"
      ;;
  esac
}

# --- freshness marker ------------------------------------------------------

mark_backup_success() { # <dir>
  mkdir -p -- "$1"
  date -u +%Y-%m-%dT%H:%M:%SZ >"$1/.last-success"
}

# Hours since the last successful backup, or nothing when unknown.
backup_age_hours() { # <dir>
  local marker="$1/.last-success" then_ts now
  [ -f "$marker" ] || return 0
  then_ts=$(date -u -d "$(cat "$marker")" +%s 2>/dev/null) || return 0
  now=$(date +%s)
  printf '%s\n' $(((now - then_ts) / 3600))
}

# --- database access -------------------------------------------------------
#
# Two modes, resolved by env:
#   MYSQL_HOST set  -> host mysql/mysqldump client
#                      (MYSQL_PORT/MYSQL_USER/MYSQL_PASSWORD)
#   otherwise       -> docker compose exec db, using the container's own
#                      MYSQL_ROOT_PASSWORD (never passed on the host command
#                      line).

use_direct_mysql() { [ -n "${MYSQL_HOST:-}" ]; }

_compose() { docker compose -f "$COMPOSE_FILE" "$@"; }

db_dump() { # logical dump of DB_NAME to stdout
  require_safe_db_name "$DB_NAME"
  if use_direct_mysql; then
    MYSQL_PWD="${MYSQL_PASSWORD:-}" mysqldump \
      --host="$MYSQL_HOST" --port="${MYSQL_PORT:-3306}" \
      --user="${MYSQL_USER:-truereport}" \
      --single-transaction --quick --routines --triggers --events \
      --no-tablespaces --default-character-set=utf8mb4 "$DB_NAME"
  else
    _compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysqldump \
--single-transaction --quick --routines --triggers --events \
--no-tablespaces --default-character-set=utf8mb4 "$@"' sh "$DB_NAME"
  fi
}

db_query() { # <schema> <sql> -> tab-separated rows, no header
  require_safe_db_name "$1"
  if use_direct_mysql; then
    MYSQL_PWD="${MYSQL_PASSWORD:-}" mysql \
      --host="$MYSQL_HOST" --port="${MYSQL_PORT:-3306}" \
      --user="${MYSQL_USER:-truereport}" -N -B "$1" -e "$2"
  else
    _compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -N -B "$1" -e "$2"' sh "$1" "$2"
  fi
}

db_restore() { # <schema>; SQL script on stdin
  require_safe_db_name "$1"
  if use_direct_mysql; then
    MYSQL_PWD="${MYSQL_PASSWORD:-}" mysql \
      --host="$MYSQL_HOST" --port="${MYSQL_PORT:-3306}" \
      --user="${MYSQL_USER:-truereport}" "$1"
  else
    _compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql "$1"' sh "$1"
  fi
}

db_server_exec() { # <sql> against the server, no schema selected
  if use_direct_mysql; then
    MYSQL_PWD="${MYSQL_PASSWORD:-}" mysql \
      --host="$MYSQL_HOST" --port="${MYSQL_PORT:-3306}" \
      --user="${MYSQL_USER:-truereport}" -e "$1"
  else
    _compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -e "$1"' sh "$1"
  fi
}

db_list_tables() { # <schema>
  db_query "$1" "SELECT table_name FROM information_schema.tables \
WHERE table_schema = '$1' AND table_type = 'BASE TABLE' ORDER BY table_name"
}

db_table_counts() { # <schema> -> "table count" lines
  local schema="$1" table
  db_list_tables "$schema" | while IFS= read -r table; do
    [ -n "$table" ] || continue
    printf '%s %s\n' "$table" "$(db_query "$schema" "SELECT COUNT(*) FROM \`$table\`")"
  done
}

# Pure comparison of two "table count" maps. Prints every mismatch and fails
# when a table is missing on either side or a count differs.
compare_table_counts() { # <expected-file> <actual-file>
  local expected="$1" actual="$2" table want got bad=0
  while read -r table want; do
    [ -n "$table" ] || continue
    got=$(awk -v t="$table" '$1 == t { print $2; exit }' "$actual")
    if [ -z "$got" ]; then
      log "MISMATCH: $table missing after restore"
      bad=$((bad + 1))
    elif [ "$got" != "$want" ]; then
      log "MISMATCH: $table expected $want restored $got"
      bad=$((bad + 1))
    fi
  done <"$expected"
  while read -r table _; do
    [ -n "$table" ] || continue
    if ! awk -v t="$table" '$1 == t { found = 1 } END { exit !found }' "$expected"; then
      log "MISMATCH: $table exists only in the restore"
      bad=$((bad + 1))
    fi
  done <"$actual"
  [ "$bad" -eq 0 ]
}
