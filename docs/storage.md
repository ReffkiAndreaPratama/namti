# Penyimpanan Awan (Cloud Storage)

Profil `storage`. Stack `stacks/storage` + opsi Samba.

## Nextcloud — awan pribadi

`nextcloud:stable` + MariaDB + Redis. Bind `127.0.0.1:8080`. Reverse proxy Caddy untuk HTTPS publik.

- Admin: `NEXTCLOUD_ADMIN_USER` / `NEXTCLOUD_ADMIN_PASSWORD` (di-generate → `stacks/storage/.env`, mode 600). **Catat.**
- DB password di `.env`. `OVERWRITEPROTOCOL=https`, `NEXTCLOUD_TRUSTED_DOMAINS`.
- Setelah reverse proxy, set `NEXTCLOUD_TRUSTED_DOMAINS=<domain-kamu>` + `OVERWRITEHOST` kalau perlu, restart.
- Fitur: file, sync desktop/mobile, kalender, kontak, Talk, dll. WebDAV `https://<domain>/remote.php/dav/files/<user>/`.

### Publikasi HTTPS

```
cloud.example.com {
    reverse_proxy 127.0.0.1:8080
    header Strict-Transport-Security max-age=31536000;
}
```

**Penting — Caddy kontainer vs host:** Nextcloud di-bind ke `127.0.0.1:8080` di **host**. 

- **Caddy di host** (`sudo apt install caddy`): `reverse_proxy 127.0.0.1:8080` ✔ (paling sederhana).
- **Caddy kontainer** (stack `hosting`): `127.0.0.1` di dalam kontainer ≠ host. Pilih:
  - `reverse_proxy host.docker.internal:8080`, dan tambah `extra_hosts: ["host.docker.internal:host-gateway"]` ke service caddy; **atau**
  - satukan jaringan: `docker network connect web storage-nextcloud-1` lalu `reverse_proxy storage-nextcloud-1:80`.

## Syncthing — sync P2P

`syncthing/syncthing`. UI `127.0.0.1:8384` (localhost; SSH tunnel/proxy). Sync port **22000 tcp+udp**, discovery **21027/udp**. Terenkripsi; tidak butuh server pusat. Buat pasangan perangkat via UI.

**Docker + UFW:** port sync `22000` di-publish `0.0.0.0` karena perlu terima koneksi; Docker melewati UFW. Pastikan memang mau; batasi di router/cloud firewall. UI tetap localhost.

## Samba — SMB/CIFS file sharing

`sudo ./scripts/setup-samba.sh` → pasang `samba`, share `/srv/samba/share`, user `samba`, password ditampilkan sekali, port **445**. `smb://<server>/share`. Kalau di belakang NAT, buka 445 di router/cloud firewall + `sudo ufw allow 445/tcp`. **Jangan expose Samba ke internet publik.**

## Backup

`sudo ./scripts/backup.sh` mencakup volume `nextcloud_html`, `db_data`, `syncthing_data`, dump DB Nextcloud, direktori. Simpan terpisah (3-2-1), uji restore. Stop Nextcloud saat restore DB.
