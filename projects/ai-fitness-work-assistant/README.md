# AI Fitness + Work Assistant (Phase 3+)

## What’s included
- **Backend:** FastAPI + SQLAlchemy + Alembic + Celery
- **DB:** PostgreSQL (optional PostGIS migration path)
- **Queue:** Redis
- **Mobile:** Flutter (macOS runnable) with simple state management and history screen

## Key architecture updates
1. **DB migrations with Alembic** (`backend/alembic/`)
   - Initial revision: `20260316_0001`
   - Optional PostGIS extension attempt with plain-Postgres fallback.
2. **Production-grade password hashing**
   - `passlib` with Argon2/Bcrypt support.
   - Legacy SHA256 (`jwt_secret + password`) verification retained for backward compatibility on login; successful login auto-rehashes to Argon2/Bcrypt.
3. **Timeline/history APIs**
   - `GET /activities/history?page=&page_size=&activity_type=`
   - `GET /music/history?page=&page_size=&status=`
4. **Music provider adapter interface**
   - Providers: `mock`, `fal` (stub), `replicate` (stub)
   - Selected by `MUSIC_PROVIDER` env var.
5. **Flutter app restructuring**
   - `models/`, `services/`, `state/`, `screens/`
   - Added history screen consuming backend APIs.

## Runbook (one-command style)
```bash
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant
cp .env.example .env

docker-compose up -d --build
# if fresh DB:
# docker-compose exec -T api alembic upgrade head
# if existing Phase-2 DB already has tables:
# docker-compose exec -T api alembic stamp head

bash backend/scripts/smoke_test.sh
```

## Useful make targets
```bash
make up            # docker-compose up -d --build
make migrate       # alembic upgrade head (local backend env)
make backend-test  # pytest
make lint          # ruff
make smoke         # curl/python smoke script
```

## API surface
- `GET /health`
- `POST /auth/register`
- `POST /auth/login`
- `POST /activities/start`
- `POST /activities/stop`
- `GET /activities/history`
- `POST /music/generate`
- `GET /music/history`
- `GET /music/tasks/{task_id}`

## Flutter (macOS)
```bash
cd mobile_app
flutter pub get
flutter run -d macos
```

## Security / secrets
- `.env` ignored by git
- `.env.example` contains placeholders only
- Do not commit provider API keys
