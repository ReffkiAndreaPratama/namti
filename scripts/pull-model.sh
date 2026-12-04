#!/usr/bin/env bash
# scripts/pull-model.sh <model> - tarik model LLM ke Ollama.
# contoh: scripts/pull-model.sh llama3.1
set -euo pipefail

SIAP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STACK="$SIAP_ROOT/stacks/ai"
MODEL="${1:-llama3.1}"
# shellcheck source=../lib/common.sh
source "$SIAP_ROOT/lib/common.sh"

need_cmd docker

# pastikan ollama jalan
if ! (cd "$STACK" && docker compose ps -q ollama 2>/dev/null | grep -q .); then
  info "Menyalakan Ollama..."
  (cd "$STACK" && docker compose up -d ollama)
fi

info "Menarik model '$MODEL' (bisa lama, model besar)..."
(cd "$STACK" && docker compose exec -T ollama ollama pull "$MODEL")

ok "Model '$MODEL' siap."
info "Tes cepat: curl -s http://127.0.0.1:11434/v1/chat/completions -H 'Content-Type: application/json' -d '{\"model\":\"$MODEL\",\"messages\":[{\"role\":\"user\",\"content\":\"hai\"}]}'"
