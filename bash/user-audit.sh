#!/usr/bin/env bash
# user-audit.sh — Local account, privilege, and SSH key audit for Linux.
# Run with sudo for complete shadow and SSH key visibility.

set -uo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; NC='\033[0m'
section() { printf "\n${CYAN}=== %s ===${NC}\n" "$1"; }

section "ACCOUNTS WITH UID 0 (should only be root)"
awk -F: '$3 == 0 {printf "%-20s home=%-25s shell=%s\n", $1, $6, $7}' /etc/passwd

section "LOGIN-ENABLED ACCOUNTS (UID >= 1000 or UID 0, non-nologin shell)"
awk -F: '($3 >= 1000 || $3 == 0) && $7 !~ /(nologin|false|sync)$/ {printf "%-20s uid=%-6s home=%-25s shell=%s\n", $1, $3, $6, $7}' /etc/passwd

section "SUDO / WHEEL GROUP MEMBERS"
if getent group sudo >/dev/null; then
  echo "sudo group : $(getent group sudo | cut -d: -f4)"
fi
if getent group wheel >/dev/null; then
  echo "wheel group: $(getent group wheel | cut -d: -f4)"
fi
if [ -d /etc/sudoers.d ]; then
  echo "sudoers.d files:"
  ls -l /etc/sudoers.d/ 2>/dev/null || echo "  (run with sudo to list)"
fi

section "ACCOUNTS WITH EMPTY PASSWORDS"
if [ -r /etc/shadow ]; then
  EMPTY=$(awk -F: '$2 == "" {print $1}' /etc/shadow)
  if [ -z "$EMPTY" ]; then
    printf "${GREEN}[OK] No accounts with empty passwords.${NC}\n"
  else
    printf "${RED}[CRITICAL] Accounts with EMPTY passwords: %s${NC}\n" "$EMPTY"
  fi
else
  echo "Cannot read /etc/shadow — re-run with sudo."
fi

section "SSH AUTHORIZED KEYS SUMMARY"
shopt -s nullglob
FOUND=0
for home in /root /home/*; do
  for keyfile in "$home"/.ssh/authorized_keys; do
    [ -f "$keyfile" ] || continue
    FOUND=1
    COUNT=$(grep -cvE '^\s*(#|$)' "$keyfile" || true)
    echo "$keyfile : $COUNT key(s)"
    awk '!/^\s*(#|$)/ {print "  ->", substr($0, index($0,$3), 80)}' "$keyfile" 2>/dev/null || true
  done
done
[ "$FOUND" -eq 0 ] && echo "No authorized_keys files found."

section "LAST 10 LOGINS"
last -n 10 2>/dev/null || echo "last command unavailable."
