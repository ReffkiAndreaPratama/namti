#!/usr/bin/env bash
#
# siap-server (namti) - ubah PC baru yang baru install Linux jadi server siap pakai.
#
#   sudo ./bootstrap.sh [opsi]
#
# Profil: hosting (Caddy+PHP+MariaDB), ai (Ollama+OpenWebUI+OpenCode),
#         storage (Nextcloud+Syncthing+Samba).
#
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACKS_DIR="${STACKS_DIR:-$SIAP_ROOT/stacks}"
SIAP_CONFIG_DIR="${SIAP_CONFIG_DIR:-/etc/siap-server}"
SIAP_DATA_DIR="${SIAP_DATA_DIR:-/srv/siap-server}"

# shellcheck source=lib/common.sh
source "$SIAP_ROOT/lib/common.sh"
# shellcheck source=lib/detect.sh
source "$SIAP_ROOT/lib/detect.sh"
# shellcheck source=lib/packages.sh
source "$SIAP_ROOT/lib/packages.sh"
# shellcheck source=lib/user.sh
source "$SIAP_ROOT/lib/user.sh"
# shellcheck source=lib/hardening.sh
source "$SIAP_ROOT/lib/hardening.sh"
# shellcheck source=lib/firewall.sh
source "$SIAP_ROOT/lib/firewall.sh"
# shellcheck source=lib/docker.sh
source "$SIAP_ROOT/lib/docker.sh"
# shellcheck source=lib/profiles.sh
source "$SIAP_ROOT/lib/profiles.sh"

# ---- defaults ----
PROFILES="${PROFILES:-hosting,ai,storage}"
ADMIN_USER="${ADMIN_USER:-}"
DOMAIN="${DOMAIN:-}"
ACME_EMAIL="${ACME_EMAIL:-}"
DISABLE_PASSWORD_AUTH=0
SKIP_DOCKER=0
SKIP_HARDENING=0
SKIP_UPDATE=0
NONINTERACTIVE="${NONINTERACTIVE:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
DRY_RUN="${DRY_RUN:-0}"

usage() {
  cat <<'EOF'
siap-server (namti) - bootstrap Linux jadi server siap pakai.

Pemakaian:
  sudo ./bootstrap.sh [opsi]

Opsi:
  --profile <list>        Profil dipisah koma. Pilihan: hosting,ai,storage,all
                          (default: hosting,ai,storage)
  --admin-user <nama>     Buat user non-root + sudo, salin kunci SSH.
  --domain <domain>       Domain utama (Caddy + contoh situs + Nextcloud trusted).
  --acme-email <email>    Email untuk sertifikat TLS Let's Encrypt.
  --disable-password-auth Matikan login SSH password (HANYA kalau ada kunci SSH!).
  --skip-docker           Jangan pasang Docker.
  --skip-hardening        Jangan hardening SSH/sysctl/fail2ban/ufw.
  --skip-update           Jangan apt/dnf update+upgrade sistem.
  --non-interactive       Tidak menanya apa pun.
  --yes, -y               Jawab 'ya' untuk konfirmasi.
  --dry-run               Tampilkan aksi tanpa mengubah sistem.
  -h, --help              Bantuan ini.

Contoh:
  sudo ./bootstrap.sh --profile all --admin-user sysadmin \
      --domain example.com --acme-email admin@example.com --disable-password-auth
EOF
}

# ---- parse argumen ----
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile|--profiles) PROFILES="${2:?butuh nilai}"; shift 2 ;;
    --admin-user)         ADMIN_USER="${2:?butuh nilai}"; shift 2 ;;
    --domain)             DOMAIN="${2:?butuh nilai}"; shift 2 ;;
    --acme-email)         ACME_EMAIL="${2:?butuh nilai}"; shift 2 ;;
    --disable-password-auth) DISABLE_PASSWORD_AUTH=1; shift ;;
    --skip-docker)        SKIP_DOCKER=1; shift ;;
    --skip-hardening)     SKIP_HARDENING=1; shift ;;
    --skip-update)        SKIP_UPDATE=1; shift ;;
    --non-interactive)    NONINTERACTIVE=1; shift ;;
    --yes|-y)             ASSUME_YES=1; shift ;;
    --dry-run)            DRY_RUN=1; shift ;;
    -h|--help)            usage; exit 0 ;;
    *) die "opsi tidak dikenal: $1 (lihat --help)" ;;
  esac
done

# propagasi ke lib
export DRY_RUN ASSUME_YES NONINTERACTIVE ADMIN_USER DOMAIN ACME_EMAIL

main() {
  require_root_or_sudo
  detect_os

  # normalisasi profil
  if [[ "$PROFILES" == "all" ]]; then PROFILES="hosting,ai,storage"; fi

  info "siap-server bootstrap"
  log  "  OS           : $OS_ID $OS_VERSION ($OS_CODENAME) [$ARCH]"
  log  "  Paket        : $PKG_MANAGER"
  log  "  Profil       : $PROFILES"
  log  "  Admin user   : ${ADMIN_USER:-<tidak ada>}"
  log  "  Domain       : ${DOMAIN:-<tidak diset>}"
  log  "  Stacks dir   : $STACKS_DIR"
  [[ "$DRY_RUN" == 1 ]] && warn "MODE DRY-RUN: tidak ada perubahan sistem."

  # Konfirmasi
  if [[ "$DRY_RUN" != 1 && "$NONINTERACTIVE" != 1 && "$ASSUME_YES" != 1 ]]; then
    if ! confirm "Lanjutkan bootstrap server ini?"; then
      warn "Dibatalkan."; exit 0
    fi
  fi

  # 1) paket sistem
  if [[ "$SKIP_UPDATE" != 1 ]]; then
    info "Memperbarui sistem..."
    pkg_update
    pkg_upgrade
  else
    pkg_update
  fi
  install_base_packages

  # 2) admin user
  if [[ -n "$ADMIN_USER" ]]; then create_admin_user "$ADMIN_USER"; fi

  # 3) hardening + firewall
  if [[ "$SKIP_HARDENING" != 1 ]]; then
    harden_ssh "$DISABLE_PASSWORD_AUTH"
    harden_sysctl
    setup_fail2ban
    setup_unattended_upgrades
    setup_firewall
  fi

  # 4) docker
  if [[ "$SKIP_DOCKER" != 1 ]]; then install_docker; fi

  # 5) direktori data
  run $SUDO install -d -m 0755 "$SIAP_DATA_DIR"
  run $SUDO install -d -m 0755 "$SIAP_CONFIG_DIR"

  # 6) profil
  IFS=',' read -r -a _profiles <<<"$PROFILES"
  local p
  for p in "${_profiles[@]}"; do
    p="${p// /}"
    [[ -z "$p" ]] && continue
    if [[ "$SKIP_DOCKER" == 1 ]]; then
      warn "profil '$p' dilewati karena --skip-docker."; continue
    fi
    run_profile "$p"
  done

  # ringkasan
  cat <<EOF

${C_GRN}${C_BOLD}siap-server selesai.${C_RST}

Langkah selanjutnya:
  - Cek layanan : ./scripts/status.sh
  - Update      : ./scripts/update.sh
  - Backup      : ./scripts/backup.sh
  - HOSTING     : edit stacks/hosting/sites.d/*.caddy + public/ lalu restart caddy
  - AI          : ./scripts/pull-model.sh llama3.1 ; buka http://127.0.0.1:3000 (tunnel SSH kalau remote)
  - STORAGE     : cek password admin di stacks/storage/.env ; Nextcloud http://127.0.0.1:8080
  - Pasang Samba (opsional): ./scripts/setup-samba.sh
  - Pasang OpenCode agent  : ./scripts/install-opencode.sh
EOF
}

main "$@"
