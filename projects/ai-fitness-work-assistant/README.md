# AI Fitness + Work Assistant

A production-minded starter for an AI fitness + work assistant:
- **Backend:** FastAPI + SQLAlchemy + Alembic + Celery
- **Infra:** PostgreSQL + Redis (Dockerized)
- **Mobile:** Flutter client

---

## Project structure

```text
ai-fitness-work-assistant/
├─ backend/                 # FastAPI app + migrations + tests
├─ mobile_app/              # Flutter app
├─ docker-compose.yml       # Full local environment
├─ .env.example             # Environment template
├─ .gitignore
└─ Makefile
```

---

## Quick start (Docker-first)

```bash
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant
cp .env.example .env

# Build & start all services
docker compose up -d --build

# For fresh DB
docker compose exec -T api alembic upgrade head

# Smoke test
bash backend/scripts/smoke_test.sh
```

API should be available at `http://localhost:8000`.

## 🎹 ACE-Step music provider

The music generation flow now relies on [ACE-Step 1.5](https://github.com/ACE-Step/ACE-Step-1.5) running locally on `http://localhost:8001`.

1. Install the `uv` package manager (`curl -LsSf https://astral.sh/uv/install.sh | sh`), then run `uv sync` inside the `ace-step` folder that lives next to this project to bootstrap the environment and download the Hugging Face checkpoints.
2. Copy `ace-step/.env.example` to `ace-step/.env`, set `PORT=8001`, and adjust any ACE-Step knobs that matter (`ACESTEP_MODEL`, `ACESTEP_AUDIO_FORMAT`, `ACESTEP_THINKING_MODE`, etc.).
3. Start the macOS API server (`CHECK_UPDATE=false ./start_api_server_macos.sh`) and keep it running while you work. The FastAPI backend calls `/release_task` + `/query_result` through `ACESTEP_API_URL`.
4. We already set `MUSIC_PROVIDER=acestep` and expose the `ACESTEP_*` configuration options in this repo’s `.env` file so the provider uses the correct URL, prompt template, and polling window.

---

## Useful commands

```bash
make up            # docker compose up -d --build
make down          # docker compose down
make migrate       # alembic upgrade head
make backend-test  # pytest
make lint          # ruff check
make smoke         # smoke test script
```

---

## Docker services

- `api` — FastAPI service
- `worker` — Celery worker
- `postgres` — PostgreSQL 16 (with healthcheck)
- `redis` — Redis 7 (with healthcheck)

Both `api` and `worker` wait for healthy `postgres` and `redis` before startup.

---

## Flutter app

```bash
cd mobile_app
flutter pub get
flutter run -d macos
```

---

## Security notes

- Keep secrets in `.env` only
- Never commit API keys or tokens
- `.env.example` is safe template only
