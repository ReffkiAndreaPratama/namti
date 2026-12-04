# Keamanan

## Tujuan

Server baru harus aman secara default. Skrip **tidak akan** mematikan kamu dari server, **tidak** mematikan auth SSH tanpa kunci, **tidak** menyimpan secret di repo.

## Firewall (UFW)

- `default deny incoming`, `default allow outgoing`.
- Izinkan **22 (SSH)**, **80 (HTTP)**, **443 (HTTPS)**.
- **Catatan Docker + UFW:** Docker menyisipkan aturan iptables sendiri; kontainer yang **publish** port `0.0.0.0:X` **tetap bisa diakses** walau UFW menolak. Mitigasi:
  - **bind ke `127.0.0.1`** untuk layanan privat (semua stack di repo ini melakukannya);
  - hanya `publish` layanan publik (Caddy 80/443, Syncthing sync, Samba);
  - jangan andalkan UFW untuk memblokir port kontainer; pakai reverse proxy + auth.
- Lihat status: `sudo ufw status verbose`.

## SSH

Drop-in `/etc/ssh/sshd_config.d/99-siap-server.conf`:

```
PermitRootLogin no
PermitEmptyPasswords no
PasswordAuthentication <yes|no>
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no
X11Forwarding no
MaxAuthTries 4
LoginGraceTime 30
```

- `--disable-password-auth` → `PasswordAuthentication no`, **tetapi** hanya kalau ditemukan `authorized_keys` non-kosong (root atau home). Jika tidak, tetap `yes` + peringatan.
- **Selalu** uji `sudo sshd -t`. Kalau konfigurasi tidak valid, drop-in ditarik.
- Reload `ssh`/`sshd`.
- **Sebelum mematikan password**, pastikan kamu punya kunci SSH berfungsi & sesi kedua terbuka!

### Pemulihan dari lockout

1. Konsol fisik / serial / panel cloud provider.
2. Edit `/etc/ssh/sshd_config.d/99-siap-server.conf`: `PasswordAuthentication yes`.
3. `sudo systemctl restart ssh`.
4. Tambah kunci publik ke `~/.ssh/authorized_keys`.

## fail2ban

Jail `sshd` di `/etc/fail2ban/jail.d/siap-server.conf`, `maxretry=4`, `bantime=1h`, `findtime=10m`. Status: `sudo fail2ban-client status sshd`.

## sysctl

`/etc/sysctl.d/99-siap-server.conf`. Termasuk anti-spoofing, abaikan redirect, syncookies, `kptr_restrict`, `dmesg_restrict`, `protected_*`. **IP forwarding tidak dipaksa mati** karena Docker membutuhkannya.

## Pembaruan otomatis

- Debian/Ubuntu: `unattended-upgrades` + `/etc/apt/apt.conf.d/20auto-upgrades`.
- Fedora/RHEL: `dnf-automatic.timer`.
- Atau `sudo ./scripts/update.sh` manual.

## Secret

- `.env` per stack dari `.env.example`; `__GENERATE__` → `gen_secret` (hex acak). Mode `600`. `.env` **di-gitignore**.
- **Jangan** commit `.env`, kunci, password. Tidak ada secret hardcoded.
- Rotasi secret berkala; `sudo ./scripts/update.sh`.
- Open WebUI `WEBUI_SECRET_KEY`, DB password, Nextcloud admin/password: di `.env`. Catat aman (manajer password).

## User

- Bootstrap dijalankan root/sudo sekali.
- `--admin-user` membuat user non-root + sudo; salin `authorized_keys`. Pakai user itu untuk operasi harian.
- `passwd` user baru untuk login password (kalau aktif).
- **Grup `docker` = setara root.** Anggota bisa mount `/` di kontainer + escalate. Hanya user tepercaya. Lihat `docs` Docker.
- sudoers `/etc/sudoers.d/90-<user>` (mode 440, divalidasi `visudo -c`).

## Backup

Lihat `scripts/backup.sh`: checksum `SHA256SUMS`, rotasi, dump DB, volume. Simpan backup **terpisah** dari server (3-2-1). **Uji restore.**

## Rekomendasi lanjutan

- Tutup port tak terpakai; hanya buka yang perlu.
- Reverse proxy Caddy + TLS untuk semua layanan publik; jangan expose DB/Open WebUI/Nextcloud langsung ke internet tanpa auth.
- `unattended-upgrades` + `fail2ban` + `ufw`.
- Kernel terbaru; reboot setelah update.
- Pantau log; `sudo scripts/status.sh`.
