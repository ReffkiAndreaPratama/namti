# Server Hosting

Profil `hosting`. Stack `stacks/hosting`.

## Komponen

- **Caddy** `caddy:2-alpine` — reverse proxy + **HTTPS otomatis** (Let's Encrypt) + HTTP/3. Port **80/443**.
- **PHP-FPM** `php:8.3-fpm-alpine` — aplikasi PHP (mis. WordPress). Webroot sama `/srv`.
- **MariaDB** `mariadb:10.11` — database (jaringan internal `web`, tidak di-publish).

## Struktur

```
stacks/hosting/
├── Caddyfile              # global + import sites.d/*.caddy
├── sites.d/*.caddy        # satu file per situs
├── public/<domain>/...    # webroot statis
├── docker-compose.yml
├── .env.example
└── .env                   # dihasilkan; secret; gitignored
```

## Situs

**Statis** (`sites.d/example.com.caddy`):

```
example.com {
    root * /srv/example.com
    file_server
    encode gzip zstd
}
```

Webroot: `stacks/hosting/public/example.com/`. `--domain example.com` membuatkan ini otomatis.

**Reverse proxy app** (mis. app di kontainer lain, jaringan `web`):

```
app.example.com {
    reverse_proxy myapp:3000
}
```

**PHP**:

```
www.example.com {
    root * /srv/www.example.com
    encode gzip zstd
    php_fastcgi php:9000
    file_server
}
```

`www.example.com` webroot `stacks/hosting/public/www.example.com`. PHP-FPM & Caddy sama-sama mount `/srv`. Jaringan `web`.

## Domain + TLS

1. Domain A/AAAA mengarah ke IP server.
2. Port **80 & 443** terbuka (UFW + router/cloud security group).
3. `--acme-email` atau `ACME_EMAIL` di `.env`.
4. `docker compose restart caddy`. Cek `docker compose logs caddy`.

## Database hosting

- MariaDB `db`, user `${DB_USER}` / `${DB_PASSWORD}`, db `${DB_NAME}` (lihat `.env`).
- Akses dari kontainer di jaringan `web`, host `db`. **Tidak** di-publish ke host. Untuk kelola, jalankan Adminer sementara di jaringan `web`, atau `docker compose exec db mariadb -uroot -p...`.

## Operasi

```bash
cd stacks/hosting
docker compose pull && docker compose up -d
docker compose restart caddy
docker compose logs -f caddy
docker compose exec db mariadb -uroot -p"$DB_ROOT_PASSWORD"
```

Backup DB termasuk di `sudo ./scripts/backup.sh`.
