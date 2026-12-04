#!/usr/bin/env bash
# lib/hardening.sh - hardening SSH + sysctl + fail2ban + pembaruan otomatis.
# shellcheck shell=bash

SSHD_BIN=""
find_sshd() {
  if have sshd; then SSHD_BIN="sshd"
  elif [[ -x /usr/sbin/sshd ]]; then SSHD_BIN="/usr/sbin/sshd"
  fi
}

# Apakah ada minimal satu authorized_keys non-kosong di sistem?
ssh_key_present() {
  [[ -s /root/.ssh/authorized_keys ]] && return 0
  local f
  for f in /home/*/.ssh/authorized_keys; do
    [[ -s "$f" ]] && return 0
  done
  return 1
}

# harden_ssh <disable_password_auth:0|1>
harden_ssh() {
  local disable_pw="${1:-0}"
  local sshd_dir="/etc/ssh/sshd_config.d"
  local main_conf="/etc/ssh/sshd_config"
  local dropin="$sshd_dir/99-siap-server.conf"

  find_sshd
  [[ -n "$SSHD_BIN" ]] || { warn "sshd tidak ditemukan; lewati hardening SSH."; return 0; }

  run $SUDO mkdir -p "$sshd_dir"

  # Pastikan sshd_config memuat drop-in.
  if [[ -f "$main_conf" ]] && ! grep -Eq '^\s*Include\s+/etc/ssh/sshd_config\.d/\*\.conf' "$main_conf"; then
    if [[ "$DRY_RUN" == 1 ]]; then
      printf '%s[dry-run]%s append Include ke %s\n' "$C_YEL" "$C_RST" "$main_conf"
    else
      printf '\nInclude /etc/ssh/sshd_config.d/*.conf\n' | $SUDO tee -a "$main_conf" >/dev/null
    fi
  fi

  local pw="yes"
  if [[ "$disable_pw" == 1 ]]; then
    if ssh_key_present; then
      pw="no"
    else
      warn "tidak menemukan authorized_keys; PasswordAuthentication TETAP aktif agar tidak terkunci."
    fi
  fi

  local tmp
  tmp="$(mktemp)"
  cat >"$tmp" <<EOF
# Dihasilkan oleh siap-server. Jangan edit manual di sini; pakai argumen bootstrap.
PermitRootLogin no
PermitEmptyPasswords no
PasswordAuthentication $pw
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no
X11Forwarding no
MaxAuthTries 4
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
AllowTcpForwarding yes
PermitTunnel no
EOF

  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s tulis %s:\n' "$C_YEL" "$C_RST" "$dropin"
    cat "$tmp"
    rm -f "$tmp"
    return 0
  fi

  $SUDO install -m 0644 "$tmp" "$dropin"
  rm -f "$tmp"

  # Validasi sebelum reload; kembalikan kalau gagal.
  if ! $SUDO "$SSHD_BIN" -t; then
    err "konfigurasi SSH tidak valid; mengembalikan drop-in."
    $SUDO rm -f "$dropin"
    return 1
  fi

  if have systemctl; then
    $SUDO systemctl reload ssh 2>/dev/null || $SUDO systemctl reload sshd 2>/dev/null || \
    $SUDO systemctl restart ssh 2>/dev/null || $SUDO systemctl restart sshd 2>/dev/null || true
  fi
  ok "SSH diperketat (PermitRootLogin no, PasswordAuthentication $pw)."
  if [[ "$pw" == "no" ]]; then
    warn "Pastikan kamu punya kunci SSH yang berfungsi SEBELUM memutus koneksi!"
  fi
}

# sysctl hardening (TIDAK menonaktifkan IP forwarding karena Docker membutuhkannya).
harden_sysctl() {
  local conf="/etc/sysctl.d/99-siap-server.conf"
  local tmp
  tmp="$(mktemp)"
  cat >"$tmp" <<'EOF'
# Dihasilkan oleh siap-server.
kernel.kptr_restrict=2
kernel.dmesg_restrict=1
kernel.unprivileged_bpf_disabled=1
kernel.yama.ptrace_scope=1
fs.protected_hardlinks=1
fs.protected_symlinks=1
fs.protected_fifos=2
fs.protected_regular=2
net.ipv4.conf.all.accept_source_route=0
net.ipv4.conf.default.accept_source_route=0
net.ipv6.conf.all.accept_source_route=0
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.default.accept_redirects=0
net.ipv6.conf.all.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv4.conf.all.rp_filter=1
net.ipv4.conf.default.rp_filter=1
net.ipv4.icmp_echo_ignore_broadcasts=1
net.ipv4.icmp_ignore_bogus_error_responses=1
net.ipv4.tcp_syncookies=1
net.ipv4.conf.all.log_martians=1
# IP forwarding dibiarkan Docker yang mengatur (net.ipv4.ip_forward).
EOF

  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s tulis %s\n' "$C_YEL" "$C_RST" "$conf"
    rm -f "$tmp"
    return 0
  fi
  $SUDO install -m 0644 "$tmp" "$conf"
  rm -f "$tmp"
  if have sysctl; then $SUDO sysctl -e --system >/dev/null 2>&1 || true; fi
  ok "sysctl hardening diterapkan."
}

setup_fail2ban() {
  pkg_install fail2ban
  local jail="/etc/fail2ban/jail.d/siap-server.conf"
  local tmp
  tmp="$(mktemp)"
  cat >"$tmp" <<'EOF'
[sshd]
enabled = true
port = ssh
filter = sshd
backend = systemd
maxretry = 4
findtime = 10m
bantime = 1h
EOF
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s tulis %s\n' "$C_YEL" "$C_RST" "$jail"
    rm -f "$tmp"
    return 0
  fi
  $SUDO install -d -m 0755 /etc/fail2ban/jail.d
  $SUDO install -m 0644 "$tmp" "$jail"
  rm -f "$tmp"
  if have systemctl; then
    $SUDO systemctl enable --now fail2ban 2>/dev/null || true
    $SUDO systemctl restart fail2ban 2>/dev/null || true
  fi
  ok "fail2ban aktif untuk SSH."
}

setup_unattended_upgrades() {
  case "$PKG_MANAGER" in
    apt)
      pkg_install unattended-upgrades apt-listchanges
      local auto="/etc/apt/apt.conf.d/20auto-upgrades"
      if [[ "$DRY_RUN" == 1 ]]; then
        printf '%s[dry-run]%s tulis %s\n' "$C_YEL" "$C_RST" "$auto"
      else
        printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\nAPT::Periodic::AutocleanInterval "7";\n' | $SUDO tee "$auto" >/dev/null
        $SUDO dpkg-reconfigure -f noninteractive unattended-upgrades 2>/dev/null || true
      fi
      ;;
    dnf|yum)
      pkg_install dnf-automatic
      if have systemctl; then $SUDO systemctl enable --now dnf-automatic.timer 2>/dev/null || true; fi
      ;;
    pacman)
      warn "pacman tidak punya pembaruan otomatis bawaan; pertimbangkan cron + 'pacman -Syu'."
      ;;
    *)
      warn "lewati pembaruan otomatis untuk manajer paket '$PKG_MANAGER'."
      ;;
  esac
  ok "pembaruan otomatis dikonfigurasi."
}
