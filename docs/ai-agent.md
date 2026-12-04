# Server Agent AI

Profil `ai`. Stack `stacks/ai`. Semua model **lokal**, tanpa kirim data keluar.

## Komponen

- **Ollama** `ollama/ollama` — runtime LLM. API **OpenAI-compatible** `http://127.0.0.1:11434/v1`. Bind localhost.
- **Open WebUI** `ghcr.io/open-webui/open-webui:main` — UI chat + **agent** (tool/function calling), RAG, multi-user. `http://127.0.0.1:3000`. Bind localhost. `WEBUI_SECRET_KEY`, `ENABLE_SIGNUP=false`. Admin **pertama** yang daftar jadi pemilik.
- **OpenCode** agent CLI (opsional, `scripts/install-opencode.sh`, paket `opencode-ai` / installer resmi).

## Tarik model

```bash
./scripts/pull-model.sh llama3.1          # atau model lain
# GPU NVIDIA: aktifkan blok `deploy` di stacks/ai + NVIDIA Container Toolkit
```

Tes:

```bash
curl -s http://127.0.0.1:11434/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"llama3.1","messages":[{"role":"user","content":"hai"}]}'
```

## Hubungkan agent (OpenCode) ke Ollama lokal

Endpoint OpenAI-compatible:

```
Base URL : http://127.0.0.1:11434/v1
API key  : (kosong / "ollama")
Model    : <nama model yang ditarik>
```

`./scripts/install-opencode.sh` memasang CLI; arahkan provider sesuai **docs OpenCode** (`opencode.json` / `opencode auth`, provider OpenAI-compatible). Jalankan `opencode` / `opencode run "..."`.

## Akses remote

UI/API bind `127.0.0.1`. Untuk akses dari komputer lain:

- **SSH tunnel** (paling aman): `ssh -L 3000:127.0.0.1:3000 -L 11434:127.0.0.1:11434 user@server`, lalu buka `http://localhost:3000`.
- Atau **reverse proxy Caddy + TLS + auth**. **Jangan** expose Ollama/Open WebUI `0.0.0.0` tanpa perlindungan. Lihat `docs/keamanan.md`.

## GPU

NVIDIA: pasang driver + **NVIDIA Container Toolkit**, uncomment blok `deploy.resources.reservations.devices` di `stacks/ai/docker-compose.yml`. AMD/Intel GPU butuh konfigurasi Ollama tambahan (lihat docs Ollama).

## Operasi

```bash
cd stacks/ai
docker compose pull && docker compose up -d
docker compose logs -f open-webui
docker compose exec ollama ollama list
docker compose exec ollama ollama pull <model>
```
