#!/usr/bin/env bash
# scripts/setup-samba.sh - file sharing SMB/CIFS (opsional).
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHARE_DIR="${SHARE_DIR:-/srv/samba/share}"
SAMBA_USER="${SAMBA_USER:-samba}"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"
# shellcheck source=../lib/detect.sh
source "$SIAP_ROOT/lib/detect.sh"
# shellcheck source=../lib/packages.sh
source "$SIAP_ROOT/lib/packages.sh"

require_root_or_sudo
detect_os

info "Memasang Samba..."
pkg_update
pkg_install samba

$SUDO install -d -m 0770 "$SHARE_DIR"

# user samba
if ! id "$SAMBA_USER" >/dev/null 2>&1; then
  $SUDO useradd -M -s /usr/sbin/nologin "$SAMBA_USER" 2>/dev/null || $SUDO useradd -M -s /bin/false "$SAMBA_USER"
fi
$SUDO chown -R "$SAMBA_USER":"$SAMBA_USER" "$SHARE_DIR" 2>/dev/null || true

# password samba (ditampilkan sekali, tidak disimpan plaintext di repo)
SAMBA_PASS="$(gen_secret 12)"
printf '%s\n%s\n' "$SAMBA_PASS" "$SAMBA_PASS" | $SUDO smbpasswd -a -s "$SAMBA_USER" >/dev/null

CONF=/etc/samba/smb.conf
MARK="# --- siap-server share ---"
if ! $SUDO grep -qF "$MARK" "$CONF" 2>/dev/null; then
  $SUDO bash -c "cat >>'$CONF' <<'EOC'

$MARK
[share]
   comment = siap-server share
   path = $SHARE_DIR
   browseable = yes
   read only = no
   guest ok = no
   valid users = $SAMBA_USER
   force user = $SAMBA_USER
   create mask = 0664
   directory mask = 0775
EOC"
fi

if have testparm; then $SUDO testparm -s >/dev/null 2>&1 || warn "testparm melaporkan peringatan."; fi
if have systemctl; then
  $SUDO systemctl enable --now smbd 2>/dev/null || $SUDO systemctl enable --now samba 2>/dev/null || true
  $SUDO systemctl enable --now nmbd 2>/dev/null || true
  $SUDO systemctl restart smbd 2>/dev/null || true
fi

# firewall (Docker tidak relevan; ini layanan host)
if have ufw; then $SUDO ufw allow 445/tcp || true; fi

cat <<EOF

Samba siap.
  Share      : $SHARE_DIR  ->  smb://<server-ip>/share
  User       : $SAMBA_USER
  Password   : $SAMBA_PASS    (tampil sekali; simpan aman!)
  Ubah       : sudo smbpasswd $SAMBA_USER
EOF
