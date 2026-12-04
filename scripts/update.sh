#!/usr/bin/env bash
# scripts/update.sh - update sistem + Docker images + restart stack.
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STACKS_DIR="${STACKS_DIR:-$SIAP_ROOT/stacks}"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"
# shellcheck source=../lib/detect.sh
source "$SIAP_ROOT/lib/detect.sh"
# shellcheck source=../lib/packages.sh
source "$SIAP_ROOT/lib/packages.sh"

require_root_or_sudo
detect_os

info "Update paket sistem..."
pkg_update
pkg_upgrade

if have docker; then
  info "Update Docker images + restart stack..."
  for d in "$STACKS_DIR"/*/; do
    [[ -f "$d/docker-compose.yml" ]] || continue
    [[ -f "$d/.env" || -f "$d/.env.example" ]] || continue
    info "  -> $d"
    (cd "$d" && docker compose pull && docker compose up -d)
  done
  docker image prune -f >/dev/null 2>&1 || true
fi

ok "Update selesai."
