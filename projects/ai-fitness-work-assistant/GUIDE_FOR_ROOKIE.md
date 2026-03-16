# GUIDE_FOR_ROOKIE.md

Practical guide for running, debugging, and managing this project.

---

## 1) What this project is

**Project path:**
`~/.openclaw/workspace/projects/ai-fitness-work-assistant`

**Main parts:**
- `backend/` → FastAPI server + DB models + migrations + tests
- `mobile_app/` → Flutter app (UI)
- `docker-compose.yml` → runs backend services
- `.env` → local runtime config

**Architecture in one line:**
Flutter UI ↔ FastAPI API ↔ PostgreSQL (+ Redis + Celery worker)

---

## 2) Tools you use daily

- **Cursor / VS Code** → coding and debugging
- **docker-compose** → start/stop backend stack
- **Flutter** → run app UI
- **Xcode** → required for macOS Flutter builds
- **Git + GitHub** → version control and backup

> On this machine, use `docker-compose` (with hyphen), not `docker compose`.

---

## 3) First-time setup (or after fresh clone)

From project root:

```bash
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant
cp .env.example .env
```

Check this key line in `.env`:

```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@postgres:5432/afwa
```

(Important: host must be `postgres`, not `localhost`, when API runs in container.)

---

## 4) Start the full backend environment

```bash
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant
docker-compose up -d --build
docker-compose exec -T api alembic upgrade head
```

Verify it works:

```bash
docker-compose ps
curl http://localhost:8000/health
```

Open API docs UI:
- http://localhost:8000/docs

---

## 5) Run the Flutter UI

Open a **new terminal**:

```bash
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant/mobile_app
flutter pub get
flutter run -d macos
```

If Flutter reports Xcode issues:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
flutter doctor -v
```

---

## 6) How to test end-to-end (UI + API)

1. Start backend with docker-compose
2. Open `http://localhost:8000/docs`
3. Test in this order:
   - `POST /auth/register`
   - `POST /auth/login`
   - Click **Authorize** and paste `Bearer <token>`
   - `POST /activities/start`
   - `POST /activities/stop`
   - `GET /activities/history`
   - `POST /music/generate`
   - `GET /music/history`
4. Run Flutter app and verify same flow in UI

---

## 7) Daily command cheat sheet

```bash
# Go to project
cd ~/.openclaw/workspace/projects/ai-fitness-work-assistant

# Start backend
docker-compose up -d --build

# Run DB migration
docker-compose exec -T api alembic upgrade head

# Backend logs
docker-compose logs -f api

# Database logs
docker-compose logs -f postgres

# Health check
curl http://localhost:8000/health

# Stop backend
docker-compose down

# Stop + wipe DB data (careful)
docker-compose down -v
```

Flutter side:

```bash
cd mobile_app
flutter pub get
flutter run -d macos
```

---

## 8) Debugging in Cursor/VS Code

### Backend
1. Open project folder
2. Start docker-compose backend
3. Watch API logs:
   ```bash
   docker-compose logs -f api
   ```
4. Edit files under `backend/app/` (auto-reload enabled)

### Flutter
1. Open `mobile_app/`
2. Run `flutter run -d macos`
3. Use hot reload:
   - `r` = hot reload
   - `R` = hot restart

---

## 9) Common issues and fixes

### Error: connection refused (localhost:5432)
Cause: DB host wrong in container env.
Fix `.env`:
```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@postgres:5432/afwa
```
Then recreate services:
```bash
docker-compose up -d --force-recreate api worker
```

### Error: `docker compose` unknown command
Use:
```bash
docker-compose ...
```

### Error: `no such service: db`
Service name is:
```bash
postgres
```

### Flutter built but app not foregrounded
Try:
```bash
flutter clean
flutter pub get
flutter run -d macos
open build/macos/Build/Products/Debug/mobile_app.app
```

---

## 10) Git workflow (safe routine)

From workspace root:

```bash
cd ~/.openclaw/workspace
git status
git add -A
git commit -m "describe your change"
git push
```

Never commit secrets:
- `.env`
- API tokens
- private keys

---

## 11) Quick "start work" checklist

- [ ] Open project in Cursor/VS Code
- [ ] `docker-compose up -d --build`
- [ ] `docker-compose exec -T api alembic upgrade head`
- [ ] `curl http://localhost:8000/health`
- [ ] `cd mobile_app && flutter run -d macos`
- [ ] test feature
- [ ] commit + push

---

If you’re stuck, collect these and share:

```bash
docker-compose ps
docker-compose logs --tail=100 api
docker-compose logs --tail=100 postgres
flutter doctor -v
```
