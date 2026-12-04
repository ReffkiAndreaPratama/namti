#!/usr/bin/env bash
# scripts/install-opencode.sh - pasang OpenCode agent CLI + hubungkan ke Ollama lokal.
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"

if have opencode; then
  ok "OpenCode sudah terpasang: $(opencode --version 2>/dev/null || echo ok)"
else
  info "Memasang OpenCode agent CLI..."
  if have npm; then
    npm i -g opencode-ai
  else
    need_cmd curl bash
    curl -fsSL https://opencode.ai/install | bash
  fi
fi

cat <<'EOF'

OpenCode terpasang. Hubungkan ke AI lokal (Ollama) di server ini:

  Endpoint OpenAI-compatible Ollama : http://127.0.0.1:11434/v1
  API key                           : kosong / "ollama" (tidak dipakai)
  Model                             : nama model yang sudah ditarik (mis. llama3.1)

Jalankan agent di terminal:
  opencode                 # interaktif
  opencode run "perbaiki bug di app.js"

Arahkan provider ke Ollama sesuai docs OpenCode (opencode.json / `opencode auth`),
atau pakai env OPENAI_BASE_URL=http://127.0.0.1:11434/v1 untuk provider OpenAI-compatible.
EOF
