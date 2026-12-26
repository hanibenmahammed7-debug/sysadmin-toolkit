#!/usr/bin/env bash
# backup-rotate.sh — Timestamped tar.gz backups with retention cleanup.
# Example: ./backup-rotate.sh -s "/etc /var/www" -d /srv/backups -k 7 -n myapp

set -euo pipefail

DEST="/srv/backups"
KEEP=7
NAME="backup"
SOURCES=""

usage() {
  echo "Usage: $0 -s \"dir1 dir2 ...\" [-d dest_dir] [-k keep_days] [-n backup_name]"
  exit 1
}

while getopts "s:d:k:n:h" opt; do
  case "$opt" in
    s) SOURCES="$OPTARG" ;;
    d) DEST="$OPTARG" ;;
    k) KEEP="$OPTARG" ;;
    n) NAME="$OPTARG" ;;
    h|*) usage ;;
  esac
done

if [ -z "$SOURCES" ]; then
  echo "ERROR: Source directories required (-s)." >&2
  usage
fi

if ! [[ "$KEEP" =~ ^[0-9]+$ ]]; then
  echo "ERROR: Retention days (-k) must be a non-negative integer." >&2
  exit 1
fi

mkdir -p "$DEST"
STAMP=$(date +%Y%m%d_%H%M%S)
ARCHIVE="$DEST/${NAME}_${STAMP}.tar.gz"
LOG="$DEST/backup.log"

# Build list of existing sources so tar never fails on a missing path
EXISTING=()
for src in $SOURCES; do
  if [ -e "$src" ]; then
    EXISTING+=("$src")
  else
    echo "[WARN] Source '$src' does not exist — skipping." | tee -a "$LOG"
  fi
done

if [ "${#EXISTING[@]}" -eq 0 ]; then
  echo "[ERROR] None of the specified sources exist. Aborting." | tee -a "$LOG" >&2
  exit 1
fi

echo "[$(date '+%F %T')] Starting backup -> $ARCHIVE" | tee -a "$LOG"
# --warning=no-file-changed avoids failing on live log files; exit code 1 = files changed
set +e
tar --warning=no-file-changed -czpf "$ARCHIVE" "${EXISTING[@]}" 2>>"$LOG"
RC=$?
set -e

if [ "$RC" -gt 1 ]; then
  echo "[ERROR] tar failed with exit code $RC. Removing partial archive." | tee -a "$LOG" >&2
  rm -f "$ARCHIVE"
  exit "$RC"
fi

SIZE=$(du -h "$ARCHIVE" | cut -f1)
echo "[$(date '+%F %T')] Backup created ($SIZE)." | tee -a "$LOG"

# Retention: delete archives of this name older than KEEP days
if [ "$KEEP" -gt 0 ]; then
  DELETED=$(find "$DEST" -maxdepth 1 -name "${NAME}_*.tar.gz" -type f -mtime +"$KEEP" -print -delete | wc -l)
  echo "[$(date '+%F %T')] Retention cleanup: removed $DELETED archive(s) older than $KEEP days." | tee -a "$LOG"
fi
