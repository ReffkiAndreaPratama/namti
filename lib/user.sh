#!/usr/bin/env bash
# lib/user.sh - pembuatan user admin tanpa-root untuk operasi harian.
# shellcheck shell=bash

# create_admin_user <nama>
create_admin_user() {
  local user="$1"
  [[ -z "$user" ]] && return 0

  if id "$user" >/dev/null 2>&1; then
    info "User '$user' sudah ada."
  else
    info "Membuat user admin '$user'..."
    run $SUDO useradd -m -s /bin/bash "$user"
  fi

  # Tambahkan ke grup sudo/wheel yang ada.
  local grp
  for grp in sudo wheel admin; do
    if getent group "$grp" >/dev/null 2>&1; then
      run $SUDO usermod -aG "$grp" "$user"
      break
    fi
  done

  # Sudoers: perlu password (aman). Tidak mengaktifkan NOPASSWD otomatis.
  local sudoers="/etc/sudoers.d/90-$user"
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s tulis %s\n' "$C_YEL" "$C_RST" "$sudoers"
  else
    printf '%s ALL=(ALL:ALL) ALL\n' "$user" | $SUDO tee "$sudoers" >/dev/null
    $SUDO chmod 0440 "$sudoers"
    if have visudo; then
      $SUDO visudo -cf "$sudoers" >/dev/null || die "sudoers untuk $user tidak valid."
    fi
  fi

  # Salin kunci SSH root (kalau ada) agar user baru bisa masuk via SSH.
  if [[ -f /root/.ssh/authorized_keys ]]; then
    run $SUDO install -d -m 0700 -o "$user" -g "$user" "/home/$user/.ssh"
    run $SUDO install -m 0600 -o "$user" -g "$user" \
      /root/.ssh/authorized_keys "/home/$user/.ssh/authorized_keys"
    ok "kunci SSH disalin ke /home/$user/.ssh/authorized_keys"
  else
    warn "tidak ada /root/.ssh/authorized_keys untuk disalin. Atur kunci SSH untuk '$user'."
  fi

  info "Setel password untuk '$user' (jika login via password aktif):"
  [[ "$DRY_RUN" == 1 || "$NONINTERACTIVE" == 1 ]] || $SUDO passwd "$user" || true
}
