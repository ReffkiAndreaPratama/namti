# siap-server (`namti`)

**Ubah PC baru yang baru install Linux jadi server siap pakai.**
Satu perintah, langsung bisa: **server hosting**, **agent AI**, **penyimpanan awan (cloud storage)**, dan lain-lain. Semua skrip bisa dijalankan di **terminal**. Aman secara default, *idempotent* (bisa dijalankan ulang).

> Bahasa: dokumentasi ini Indonesia. Kode & komentar skrip campur Indonesia/Inggris.

---

## Daftar isi

- [Apa yang kamu dapat](#apa-yang-kamu-dapat)
- [Kebutuhan](#kebutuhan)
- [Mulai cepat (terminal)](#mulai-cepat-terminal)
- [Profil](#profil)
- [Opsi bootstrap](#opsi-bootstrap)
- [Perintah harian](#perintah-harian)
- [`make` targets](#make-targets)
- [Struktur repo](#struktur-repo)
- [Keamanan](#keamanan)
- [Hosting](#hosting) · [AI Agent](#ai-agent) · [Cloud Storage](#cloud-storage)
- [Backup & update](#backup--update)
- [Distro yang didukung](#distro-yang-didukung)
- [GitHub](#github)
- [Pemecahan masalah](#pemecahan-masalah)

---

## Apa yang kamu dapat

Dengan satu `bootstrap.sh`, PC baru dapat:

1. **Update & hardening sistem**: update paket, pembaruan otomatis, SSH diperketat, sysctl hardening, **fail2ban**, **firewall UFW**, user admin non-root + sudo.
2. **Docker Engine + Docker Compose** terpasang & aktif.
3. **Server hosting** (`hosting`): **Caddy** (HTTPS otomatis via Let's Encrypt), situs statis, **PHP-FPM**, **MariaDB**, reverse proxy per-situs.
4. **Server agent AI** (`ai`): **Ollama** (LLM lokal, API OpenAI-compatible), **Open WebUI** (UI chat + agent/tool calling), skrip pasang **OpenCode** agent CLI, tarik model.
5. **Penyimpanan awan** (`storage`): **Nextcloud** (awan pribadi: file, kalender, kontak...), **Syncthing** (sync P2P terenkripsi), opsional **Samba** (SMB file sharing).
6. **Operasional**: `update`, `backup` (+rotasi + checksum + dump DB + volume Docker), `status`, `pull-model`, dll.

---

## Kebutuhan

- PC/server dengan **Linux** baru terpasang (distro apa pun; Debian/Ubuntu paling aman).
- Akses **root** atau user dengan **sudo**.
- Koneksi **internet** (untuk update paket, unduh Docker, pull image, tarik model LLM).
- (Disarankan) **kunci SSH** (`~/.ssh/authorized_keys`) sebelum `--disable-password-auth`.
- Untuk hosting publik + TLS otomatis: **nama domain** mengarah ke IP server + port **80/443** terbuka.
- Untuk LLM lokal yang lancar: RAM cukup; **GPU NVIDIA opsional** (lihat `stacks/ai`).

---

## Mulai cepat (terminal)

Di PC baru:

```bash
# 1. dapatkan repo
git clone <URL-repo-kamu> siap-server
cd siap-server

# 2. (disarankan) pakai kunci SSH dulu, bukan password
ssh-keygen -t ed25519            # kalau belum punya
ssh-copy-id user@server-kamu     # salin kunci

# 3. jalankan bootstrap (butuh root/sudo)
sudo ./bootstrap.sh
# atau alias:
sudo ./nyaa.sh
```

Mode aman / non-interaktif penuh:

```bash
sudo ./bootstrap.sh \
  --profile all \
  --admin-user sysadmin \
  --domain example.com \
  --acme-email admin@example.com \
  --disable-password-auth \
  --non-interactive --yes
```

Lihat dulu tanpa mengubah apa pun:

```bash
sudo ./bootstrap.sh --dry-run --non-interactive
```

Bantuan:

```bash
./bootstrap.sh --help
```

---

## Profil

`--profile` menerima daftar dipisah koma, atau `all`. Default `hosting,ai,storage`.

| Profil | Isi |
|---|---|
| `hosting` | Caddy (80/443, TLS auto), situs statis + PHP-FPM + MariaDB. |
| `ai` | Ollama + Open WebUI + (skrip) OpenCode agent. |
| `storage` | Nextcloud + MariaDB + Redis + Syncthing. |
| `all` | Semua profil di atas. |

Contoh hanya satu profil:

```bash
sudo ./bootstrap.sh --profile ai
```

---

## Opsi bootstrap

```
--profile <list>        hosting,ai,storage atau all
--admin-user <nama>     buat user non-root + sudo, salin kunci SSH
--domain <domain>       domain utama (Caddy + contoh situs + trusted Nextcloud)
--acme-email <email>    email sertifikat TLS Let's Encrypt
--disable-password-auth matikan login SSH password (HANYA kalau ada kunci SSH!)
--skip-docker           jangan pasang Docker
--skip-hardening        jangan hardening SSH/sysctl/fail2ban/ufw
--skip-update           jangan update/upgrade sistem
--non-interactive       tidak menanya
--yes, -y               jawab ya untuk konfirmasi
--dry-run               tampilkan aksi tanpa mengubah sistem
-h, --help              bantuan
```

Variabel lingkungan juga bisa dipakai: `PROFILES`, `ADMIN_USER`, `DOMAIN`, `ACME_EMAIL`, `STACKS_DIR`, `SIAP_DATA_DIR`, `DRY_RUN`, dll.

---

## Perintah harian

Semua ada di `scripts/` (butuh `sudo` untuk beberapa):

```bash
./scripts/status.sh                 # ringkasan kesehatan server
sudo ./scripts/update.sh            # update sistem + image + restart stack
sudo ./scripts/backup.sh            # backup -> /var/backups/siap-server/<timestamp>
./scripts/pull-model.sh llama3.1    # tarik model LLM ke Ollama
./scripts/install-opencode.sh       # pasang OpenCode agent CLI
sudo ./scripts/setup-samba.sh       # file sharing SMB/CIFS (opsional)
```

**Alias `nyaa`:** `sudo ./nyaa.sh <opsi>` = `sudo ./bootstrap.sh <opsi>`.

---

## `make` targets

```bash
make help
make setup ARGS="--profile all"   # sudo ./bootstrap.sh
make update                        # sudo ./scripts/update.sh
make backup                        # sudo ./scripts/backup.sh
make status                        # ./scripts/status.sh
make pull-model MODEL=llama3.1
make opencode
make samba
make check                         # cek sintaks bash
make lint                          # shellcheck
```

---

## Struktur repo

```
.
├── bootstrap.sh            # entry utama
├── nyaa.sh                 # alias bootstrap
├── Makefile
├── lib/
│   ├── common.sh           # logging, helper, gen_secret, run/dry-run
│   ├── detect.sh           # deteksi OS + manajer paket
│   ├── packages.sh         # apt/dnf/yum/pacman/zypper
│   ├── user.sh             # admin user + sudo + salin kunci SSH
│   ├── hardening.sh        # SSH, sysctl, fail2ban, pembaruan otomatis
│   ├── firewall.sh         # UFW
│   ├── docker.sh           # Docker Engine + Compose
│   └── profiles.sh         # hosting / ai / storage
├── stacks/
│   ├── hosting/            # Caddyfile, sites.d, public, docker-compose, .env.example
│   ├── ai/                 # Ollama + Open WebUI
│   └── storage/            # Nextcloud + Syncthing
├── scripts/                # update, backup, status, pull-model, setup-samba, install-opencode
├── docs/                   # panduan lebih dalam
└── .github/workflows/lint.yml
```

---

## Keamanan

Lihat **[docs/keamanan.md](docs/keamanan.md)**. Ringkasan:

- Firewall **UFW**: *deny incoming*; hanya **22/80/443** default. **Catatan penting:** kontainer Docker yang *publish* port **melewati UFW**; karena itu layanan privat di-*bind* ke `127.0.0.1`. Jangan publish DB ke `0.0.0.0`.
- **SSH**: `PermitRootLogin no`, `PasswordAuthentication` (bisa dimatikan via `--disable-password-auth`, **hanya kalau ada kunci SSH**; skrip melindungi dari lockout), `MaxAuthTries`, drop-in `/etc/ssh/sshd_config.d/99-siap-server.conf`, validasi `sshd -t`.
- **fail2ban** SSH, **sysctl** hardening, **pembaruan otomatis**.
- **Secret**: `__GENERATE__` → password acak; disimpan di `.env` (mode `600`), `.env` **di-gitignore**, tidak pernah dicommit. Jangan pakai password contoh.
- **User non-root** + sudo; grup `docker` = setara root (lihat catatan).
- **Backup** + checksum + rotasi.

---

## Hosting

Lihat **[docs/hosting.md](docs/hosting.md)**.

- Reverse proxy **Caddy** + **HTTPS otomatis**.
- Situs per-file di `stacks/hosting/sites.d/*.caddy`, webroot `stacks/hosting/public/<domain>`.
- Statis + **PHP-FPM** + **MariaDB**.
- Contoh `sites.d/example.com.caddy`; `--domain example.com` membuatkan situs.
- Restart: `cd stacks/hosting && docker compose restart caddy`.

---

## AI Agent

Lihat **[docs/ai-agent.md](docs/ai-agent.md)**.

- **Ollama** LLM lokal; API OpenAI-compatible `http://127.0.0.1:11434/v1`.
- `./scripts/pull-model.sh llama3.1`.
- **Open WebUI** `http://127.0.0.1:3000` (admin pertama jadi pemilik; `ENABLE_SIGNUP=false`).
- **OpenCode** agent CLI: `./scripts/install-opencode.sh`, arahkan provider ke endpoint Ollama.
- Ekspos UI publik hanya via reverse proxy + TLS + auth; jangan `0.0.0.0` tanpa perlindungan.
- (Opsional) GPU NVIDIA + NVIDIA Container Toolkit di `stacks/ai`.

---

## Cloud Storage

Lihat **[docs/storage.md](docs/storage.md)**.

- **Nextcloud** awan pribadi `http://127.0.0.1:8080` → reverse proxy HTTPS; password admin di `stacks/storage/.env`.
- **Syncthing** sync `http://127.0.0.1:8384`, sync port 22000; **dokumentasi Docker-vs-UFW**.
- **Samba** `./scripts/setup-samba.sh` → `smb://server/share`.
- Backup terintegrasi `scripts/backup.sh`.

---

## Backup & update

```bash
sudo ./scripts/backup.sh        # direktori + volume Docker + dump DB + checksum, rotasi
sudo ./scripts/update.sh        # sistem + image + restart
```

Backup tersimpan di `/var/backups/siap-server/<timestamp>/`. `RETENTION_DAYS` (default 14). **Uji restore.** Jadwalkan via cron/systemd timer.

---

## Distro yang didukung

Manajer paket `apt`, `dnf`, `yum`, `pacman`, `zypper`. Keluarga Debian/Ubuntu paling diuji. Docker via skrip resmi `get.docker.com`. **Hardening SSH** mengasumsikan `/etc/ssh/sshd_config.d/*.conf` didukung (skrip menambah `Include` kalau kurang).

---

## GitHub

```bash
git remote add origin git@github.com:<user>/<repo>.git
git push -u origin main
```

CI `.github/workflows/lint.yml` menjalankan **shellcheck** + cek sintaks. **Jangan commit `.env`/secret** (sudah di-`.gitignore`).

---

## Pemecahan masalah

- **Terkunci dari SSH setelah hardening?** Dari konsol fisik/serial, cek `/etc/ssh/sshd_config.d/99-siap-server.conf`, set `PasswordAuthentication yes`, `sudo systemctl restart ssh`. Skrip menolak mematikan password auth tanpa `authorized_keys`.
- **`docker: permission denied`?** Login ulang (grup `docker`), atau `sudo docker ...`. Grup `docker` = setara root.
- **Caddy tidak dapat sertifikat?** Pastikan domain mengarah ke IP server, port 80/443 terbuka, `ACME_EMAIL`, cek `docker compose logs caddy`.
- **UFW + Docker bocor?** Layanan privat harus `127.0.0.1`. Publish `0.0.0.0` melewati UFW. Lihat docs keamanan.
- **Cek sintaks:** `make check`. **Lint:** `make lint` (butuh `shellcheck`).
- **Lihat rencana tanpa eksekusi:** `--dry-run`.

---

## Lisensi

MIT (lihat [LICENSE](LICENSE)).
