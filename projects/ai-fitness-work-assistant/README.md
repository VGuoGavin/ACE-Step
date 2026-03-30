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
├─ scripts/                 # Helpers for starting the stack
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

Use `scripts/start-stack.sh` instead of those commands if you prefer a single helper that validates the ACE-Step host before bringing up Docker. When you want to launch the entire suite (ACE-Step + backend + migrations) with a single command, run `scripts/start-all.sh`. It will start ACE-Step in the background, wait for `/health`, bring up the containers, and remind you how to run the Flutter client.

The helper scripts now automatically set `ACESTEP_STREAM_HOST_OVERRIDE=127.0.0.1`, so generated `stream_url`s will resolve correctly from Flutter running on the host. If you prefer another host address, override it before running the scripts.

API should be available at `http://localhost:8000`.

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

---

## Version history

- `2026-03-29`: Floating player now pulls ranked pool playlists (backend returns `pool_entries`, player displays multiple tracks) so Next/Prev cycles through cached songs instead of replaying a single track.
- `2026-03-30`: Floating player switched to the shared `GlobalMusicPlayer`, so playback survives closing the music page, controls stay in sync across screens, and tapping Play with no history loads a default pool playlist. AppState now mirrors `musicHistory` to the global queue and exposes a helper to prime the default mix.
