#!/usr/bin/env bash
# scripts/status.sh - ringkasan kesehatan server.
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STACKS_DIR="${STACKS_DIR:-$SIAP_ROOT/stacks}"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"

hr() { printf '%s\n' "----------------------------------------"; }

info "SISTEM"; hr
uname -srmo 2>/dev/null || uname -a
if have uptime; then uptime; fi
echo

info "DISK"; hr
df -hT / /srv 2>/dev/null || df -h
echo

info "MEMORI"; hr
free -h 2>/dev/null || true
echo

info "PORT TERBUKA (listening)"; hr
if have ss; then ss -tulpnH 2>/dev/null | sort -k5 || true
elif have netstat; then netstat -tulpn 2>/dev/null | grep LISTEN || true; fi
echo

info "FIREWALL"; hr
if have ufw; then $SUDO ufw status verbose 2>/dev/null || sudo ufw status verbose 2>/dev/null || ufw status 2>/dev/null || true; fi
echo

info "FAIL2BAN"; hr
if have fail2ban-client; then sudo fail2ban-client status 2>/dev/null || true; fi
echo

if have docker; then
  info "DOCKER CONTAINER"; hr
  docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null || true
  echo
  for d in "$STACKS_DIR"/*/; do
    [[ -f "$d/docker-compose.yml" ]] || continue
    info "STACK: $(basename "$d")"; hr
    (cd "$d" && docker compose ps 2>/dev/null) || true
    echo
  done
fi
