#!/usr/bin/env bash
# scripts/backup.sh - backup direktori + volume Docker + dump DB.
# Output: $BACKUP_DIR/<timestamp>/...
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STACKS_DIR="${STACKS_DIR:-$SIAP_ROOT/stacks}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/siap-server}"
SIAP_DATA_DIR="${SIAP_DATA_DIR:-/srv/siap-server}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"

require_root_or_sudo
need_cmd tar

stamp="$(date +%Y%m%d-%H%M%S)"
dest="$BACKUP_DIR/$stamp"
mkdir -p "$dest"

info "Backup -> $dest"

# 1) direktori
dirs=()
for d in "$SIAP_ROOT/stacks" "$SIAP_DATA_DIR" /srv /home; do
  [[ -e "$d" ]] && dirs+=("$d")
done
if [[ ${#dirs[@]} -gt 0 ]]; then
  tar -czf "$dest/system-dirs.tar.gz" "${dirs[@]}" 2>/dev/null || warn "sebagian file tidak bisa dibaca."
fi

# 2) volume Docker
if have docker; then
  # dump DB Nextcloud kalau jalan
  d="$STACKS_DIR/storage"
  if [[ -f "$d/docker-compose.yml" ]]; then
    (cd "$d" && docker compose exec -T db mariadb-dump \
      -uroot -p"$(kv_get NEXTCLOUD_DB_ROOT_PASSWORD "$d/.env")" --all-databases \
      >"$dest/nextcloud-db.sql" 2>/dev/null) || warn "dump Nextcloud DB dilewati."
  fi
  d="$STACKS_DIR/hosting"
  if [[ -f "$d/docker-compose.yml" ]]; then
    (cd "$d" && docker compose exec -T db mariadb-dump \
      -uroot -p"$(kv_get DB_ROOT_PASSWORD "$d/.env")" --all-databases \
      >"$dest/hosting-db.sql" 2>/dev/null) || warn "dump hosting DB dilewati."
  fi

  # volume named
  while IFS= read -r vol; do
    [[ -z "$vol" ]] && continue
    info "  volume: $vol"
    docker run --rm -v "$vol":/src:ro -v "$dest":/dst alpine \
      tar czf "/dst/vol-$vol.tar.gz" -C /src . 2>/dev/null || warn "volume $vol dilewati."
  done < <(docker volume ls -q 2>/dev/null || true)
fi

# 3) checksum
( cd "$dest" && find . -type f ! -name 'SHA256SUMS*' -exec sha256sum {} + > SHA256SUMS.tmp 2>/dev/null && mv SHA256SUMS.tmp SHA256SUMS ) || true

# 4) rotasi
find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d -mtime +"$RETENTION_DAYS" -exec rm -rf {} + 2>/dev/null || true

ok "Backup selesai: $dest"
