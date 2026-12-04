#!/usr/bin/env bash
# lib/docker.sh - pasang Docker Engine + Compose plugin.
# shellcheck shell=bash

ADMIN_USER="${ADMIN_USER:-}"

install_docker() {
  if have docker; then
    info "Docker sudah terpasang: $(docker --version 2>/dev/null || true)"
  else
    info "Memasang Docker Engine (skrip resmi get.docker.com)..."
    case "$PKG_MANAGER" in
      pacman)
        pkg_install docker docker-compose
        ;;
      *)
        need_cmd curl
        if [[ "$DRY_RUN" == 1 ]]; then
          printf '%s[dry-run]%s curl -fsSL https://get.docker.com | %s sh\n' "$C_YEL" "$C_RST" "${SUDO:-sudo}"
        else
          curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
          $SUDO sh /tmp/get-docker.sh
          rm -f /tmp/get-docker.sh
        fi
        ;;
    esac
  fi

  if have systemctl; then
    run $SUDO systemctl enable --now docker 2>/dev/null || true
  fi

  # Tambahkan admin user ke grup docker (root-equivalent! lihat docs).
  if [[ -n "$ADMIN_USER" ]]; then
    run $SUDO usermod -aG docker "$ADMIN_USER" || true
    warn "User '$ADMIN_USER' ditambahkan ke grup 'docker' (setara root). Login ulang agar berlaku."
  fi

  # Verifikasi compose v2.
  if have docker; then
    if ! docker compose version >/dev/null 2>&1; then
      warn "Docker Compose v2 belum terdeteksi; memasang plugin..."
      case "$PKG_MANAGER" in
        apt) pkg_install docker-compose-plugin ;;
        dnf|yum) pkg_install docker-compose-plugin ;;
        pacman) pkg_install docker-compose ;;
        *) : ;;
      esac
    fi
    docker compose version 2>/dev/null || true
  fi

  ok "Docker siap."
}
