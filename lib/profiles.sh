#!/usr/bin/env bash
# lib/profiles.sh - profil siap-server: hosting, ai, storage.
# shellcheck shell=bash

DOMAIN="${DOMAIN:-}"
ACME_EMAIL="${ACME_EMAIL:-}"

# ensure_env <dir-stack>
# Salin .env.example -> .env, generate secret acak untuk penanda __GENERATE__,
# ganti __DOMAIN__ / __ACME_EMAIL__.
ensure_env() {
  local dir="$1"
  local example="$dir/.env.example"
  local envfile="$dir/.env"

  [[ -f "$example" ]] || return 0
  if [[ -f "$envfile" ]]; then return 0; fi

  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s buat %s dari .env.example + generate secret\n' "$C_YEL" "$C_RST" "$envfile"
    return 0
  fi

  cp "$example" "$envfile"

  # generate secret unik per kemunculan __GENERATE__ (GNU sed 0,/re/)
  while grep -q '__GENERATE__' "$envfile"; do
    local secret
    secret="$(gen_secret)"
    sed -i "0,/__GENERATE__/s//$secret/" "$envfile"
  done

  # placeholder domain/email
  sed -i -e "s|__DOMAIN__|${DOMAIN}|g" -e "s|__ACME_EMAIL__|${ACME_EMAIL}|g" "$envfile"

  chmod 600 "$envfile"
  ok "dibuat $envfile (secret di-generate; jangan commit)."
}

# compose <dir> <args...>
compose() {
  local dir="$1"; shift
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s (cd %s && docker compose' "$C_YEL" "$C_RST" "$dir"
    printf ' %q' "$@"
    printf ')\n'
    return 0
  fi
  (cd "$dir" && docker compose "$@")
}

# ---------------------------------------------------------------------------
# HOSTING
# ---------------------------------------------------------------------------
profile_hosting() {
  local dir="$STACKS_DIR/hosting"
  info "Profil HOSTING: Caddy (HTTPS otomatis) + situs + MariaDB + PHP-FPM..."
  ensure_env "$dir"

  local sites_d="$dir/sites.d" public="$dir/public"
  [[ "$DRY_RUN" == 1 ]] || mkdir -p "$sites_d" "$public"

  # Contoh situs statis.
  if [[ ! -f "$sites_d/example.com.caddy" && "$DRY_RUN" != 1 ]]; then
    cat >"$sites_d/example.com.caddy" <<'EOF'
# Situs statis. Ubah nama domain + root sesuai kebutuhan.
example.com {
    root * /srv/example.com
    file_server
    encode gzip zstd
}
EOF
  fi
  if [[ ! -d "$public/example.com" && "$DRY_RUN" != 1 ]]; then
    mkdir -p "$public/example.com"
    cat >"$public/example.com/index.html" <<'EOF'
<!doctype html><html lang="id"><meta charset="utf-8">
<title>siap-server</title><h1>Server siap!</h1><p>Ganti konten ini.</p>
EOF
  fi

  # Situs domain user (kalau --domain).
  if [[ -n "$DOMAIN" && "$DRY_RUN" != 1 ]]; then
    mkdir -p "$public/$DOMAIN" "$sites_d"
    cat >"$sites_d/$DOMAIN.caddy" <<EOF
$DOMAIN {
    root * /srv/$DOMAIN
    file_server
    encode gzip zstd
}
EOF
    [[ -f "$public/$DOMAIN/index.html" ]] || cp "$public/example.com/index.html" "$public/$DOMAIN/index.html" 2>/dev/null || true
  fi

  compose "$dir" pull
  compose "$dir" up -d
  ok "HOSTING naik di port 80/443. Situs: $sites_d ; webroot: $public"
}

# ---------------------------------------------------------------------------
# AI AGENT
# ---------------------------------------------------------------------------
profile_ai() {
  local dir="$STACKS_DIR/ai"
  info "Profil AI: Ollama (LLM lokal) + Open WebUI (agent/chat) + endpoint OpenAI-compatible..."
  ensure_env "$dir"
  compose "$dir" pull
  compose "$dir" up -d
  ok "AI naik. Open WebUI: http://127.0.0.1:3000 ; Ollama API: http://127.0.0.1:11434/v1"
  info "Tarik model LLM:  scripts/pull-model.sh <nama-model>   (mis. llama3.1)"
  info "Agent CLI:       scripts/install-opencode.sh   (OpenCode + provider Ollama)"
}

# ---------------------------------------------------------------------------
# CLOUD STORAGE
# ---------------------------------------------------------------------------
profile_storage() {
  local dir="$STACKS_DIR/storage"
  info "Profil STORAGE: Nextcloud (awan pribadi) + Syncthing (sync)..."
  ensure_env "$dir"
  compose "$dir" pull
  compose "$dir" up -d
  ok "STORAGE naik. Nextcloud: http://127.0.0.1:8080 ; Syncthing: http://127.0.0.1:8384"
  info "Cek .env di $dir untuk password admin yang di-generate."
  info "Samba file sharing (opsional): scripts/setup-samba.sh"
}

# run_profile <nama>
run_profile() {
  case "$1" in
    hosting) profile_hosting ;;
    ai)      profile_ai ;;
    storage) profile_storage ;;
    *) warn "profil tidak dikenal: $1" ;;
  esac
}
