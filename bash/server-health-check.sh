#!/usr/bin/env bash
# server-health-check.sh — Quick operational snapshot of a Linux server.
# Usage: sudo ./server-health-check.sh   (sudo optional, gives fuller detail)

set -uo pipefail

RED='\033[0;31m'; YELLOW='\033[1;33m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; NC='\033[0m'
section() { printf "\n${CYAN}=== %s ===${NC}\n" "$1"; }

DISK_WARN=85
LOAD_WARN_FACTOR=2

section "HOST & UPTIME"
printf "Hostname : %s\n" "$(hostname -f 2>/dev/null || hostname)"
printf "Kernel   : %s\n" "$(uname -srmo)"
uptime

section "LOAD AVERAGE"
read -r LOAD1 LOAD5 LOAD15 _ < /proc/loadavg
CORES=$(nproc 2>/dev/null || echo 1)
LIMIT=$(awk -v c="$CORES" -v f="$LOAD_WARN_FACTOR" 'BEGIN { printf "%.1f", c * f }')
printf "1m: %s  5m: %s  15m: %s  (cores: %s, warn threshold: %s)\n" "$LOAD1" "$LOAD5" "$LOAD15" "$CORES" "$LIMIT"
awk -v l="$LOAD1" -v lim="$LIMIT" 'BEGIN { exit !(l > lim) }' \
  && printf "${YELLOW}[WARN] 1-minute load average exceeds threshold.${NC}\n" \
  || printf "${GREEN}[OK] Load within expected range.${NC}\n"

section "MEMORY"
free -h

section "DISK USAGE (local filesystems)"
df -hP -x tmpfs -x devtmpfs -x overlay 2>/dev/null | awk 'NR==1 || $5+0 >= 1' | while IFS= read -r line; do
  pct=$(echo "$line" | awk '{print $5}' | tr -d '%')
  if [[ "$line" == Filesystem* ]]; then
    echo "$line"
  elif [[ "$pct" =~ ^[0-9]+$ ]] && [ "$pct" -ge "$DISK_WARN" ]; then
    printf "${RED}%s  [HIGH USAGE]${NC}\n" "$line"
  else
    echo "$line"
  fi
done

section "TOP 5 PROCESSES BY CPU"
ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6

section "TOP 5 PROCESSES BY MEMORY"
ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -n 6

section "SYSTEMD — FAILED UNITS"
if command -v systemctl >/dev/null 2>&1; then
  FAILED=$(systemctl --failed --no-legend --plain 2>/dev/null)
  if [ -z "$FAILED" ]; then
    printf "${GREEN}[OK] No failed systemd units.${NC}\n"
  else
    printf "${RED}%s${NC}\n" "$FAILED"
  fi
else
  echo "systemctl not available on this host."
fi

section "LISTENING TCP/UDP PORTS"
if command -v ss >/dev/null 2>&1; then
  ss -tulnp 2>/dev/null | head -n 30
else
  netstat -tulnp 2>/dev/null | head -n 30 || echo "Neither ss nor netstat found."
fi

section "WHO IS LOGGED IN"
who 2>/dev/null || echo "No active sessions."
