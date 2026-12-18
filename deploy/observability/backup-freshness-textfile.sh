#!/usr/bin/env bash
# M6-07: expose the M6-02 backup freshness marker to Prometheus through the
# node_exporter textfile collector (or any textfile-compatible exporter).
#
# The backup run writes $BACKUP_DIR/.last-success (UTC timestamp) on success
# (deploy/backup/backup-lib.sh mark_backup_success). This script turns it into
#   truereport_backup_last_success_timestamp_seconds <unix seconds>
# so alerts.yml can fire TrueReportBackupStale after 36h (RPO is 24h).
#
# Install (ops, on the host that runs the backup):
#   install -m 0755 deploy/observability/backup-freshness-textfile.sh \
#     /usr/local/bin/truereport-backup-freshness
#   # every 5 minutes, env BACKUP_DIR / TEXTFILE_DIR as needed:
#   */5 * * * * BACKUP_DIR=/var/backups/truereport \
#     TEXTFILE_DIR=/var/lib/node_exporter/textfile \
#     /usr/local/bin/truereport-backup-freshness
# and scrape node_exporter (--collector.textfile.directory=<TEXTFILE_DIR>).
# Without this collector the TrueReportBackupMetricMissing alert says so
# instead of staying silent - see deploy/OBSERVABILITY.md §7.
#
# Env: BACKUP_DIR (default /var/backups/truereport),
#      TEXTFILE_DIR (default /var/lib/node_exporter/textfile).
set -euo pipefail

METRIC="truereport_backup_last_success_timestamp_seconds"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/truereport}"
TEXTFILE_DIR="${TEXTFILE_DIR:-/var/lib/node_exporter/textfile}"
OUT="${TEXTFILE_DIR}/truereport_backup.prom"
MARKER="${BACKUP_DIR}/.last-success"

mkdir -p -- "$TEXTFILE_DIR"
tmp="${OUT}.$$"
trap 'rm -f -- "$tmp"' EXIT

{
  printf '# HELP %s Unix time of the last successful backup (M6-02 .last-success marker).\n' "$METRIC"
  printf '# TYPE %s gauge\n' "$METRIC"
  if [ -f "$MARKER" ]; then
    ts="$(date -u -d "$(cat -- "$MARKER")" +%s 2>/dev/null || true)"
    if [ -n "$ts" ]; then
      printf '%s %s\n' "$METRIC" "$ts"
    fi
  fi
} >"$tmp"

# Atomic replace: the exporter never reads a half-written file.
mv -f -- "$tmp" "$OUT"
