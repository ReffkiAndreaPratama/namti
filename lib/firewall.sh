#!/usr/bin/env bash
# lib/firewall.sh - UFW + port dasar.
# shellcheck shell=bash

# Port yang selalu dibuka.
FW_ALLOW_PORTS=(22 80 443)

setup_firewall() {
  if ! have ufw; then pkg_install ufw; fi

  # kalau dry-run, ufw mungkin belum benar-benar terpasang
  if [[ "$DRY_RUN" != 1 ]] && ! have ufw; then warn "ufw tidak tersedia; lewati firewall."; return 0; fi

  run $SUDO ufw default deny incoming
  run $SUDO ufw default allow outgoing

  local p
  for p in "${FW_ALLOW_PORTS[@]}"; do
    run $SUDO ufw allow "$p/tcp"
  done

  # SSH nama aplikasi kalau ada.
  run $SUDO ufw allow OpenSSH 2>/dev/null || true

  run $SUDO ufw --force enable
  ok "UFW aktif: deny incoming; izinkan SSH(22), HTTP(80), HTTPS(443)."
  warn "Catatan Docker: kontainer yang publish port 0.0.0.0 melewati UFW. Selalu bind ke 127.0.0.1 untuk layanan privat."
}
