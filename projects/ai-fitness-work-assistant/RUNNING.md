# Running the AI Fitness + Work Assistant Stack

This document distills everything you need to reproduce the environment from scratch on any other macOS machine (or similar host). Follow these sections in order.

## 1. Prerequisites

1. Install [Homebrew](https://brew.sh) if missing.
2. Install required tools:
   ```bash
   brew install git docker docker-compose flutter cocoapods
   ```
3. Launch Docker Desktop and ensure the daemon is running (`docker info`).
4. Add your GitHub SSH key or configure HTTPS credentials so you can clone/push the repo.
5. Install ACE-Step helpers:
   ```bash
   curl -LsSf https://astral.sh/uv/install.sh | sh
   ```

## 2. Clone the project

```bash
git clone https://github.com/VGuoGavin/workspace.git ~/projects/ai-fitness-work-assistant
cd ~/projects/ai-fitness-work-assistant
```

## 3. Configure ACE-Step (music provider)

1. Change to the `ace-step` directory (it's a sibling repo inside the workspace). Run `uv sync --offline` once so all Python/model dependencies are cached.
2. Set the environment overrides (either via editing `ace-step/.env` or using exports):
   ```bash
   export PYTORCH_MPS_HIGH_WATERMARK_RATIO=0.0
   export PYTORCH_MPS_LOW_WATERMARK_RATIO=0.0
   export CHECK_UPDATE=false
   ```
3. Launch the server and keep it running while working:
   ```bash
   cd ~/.openclaw/workspace/ace-step
   ./start_api_server_macos.sh
   ```
   - This exposes the ACE-Step API on `http://127.0.0.1:8001`.
   - The hardware-friendly config in this repo forces `ACESTEP_INIT_LLM=false`, uses `acestep-v15-base`, and limits the batch size/duration. Adjust `ACESTEP_POLL_INTERVAL`/`ATTEMPTS` in the UI `.env` if needed.

## 4. Configure and start the backend (FastAPI + Celery)

1. Copy `.env.example` → `.env` (the template already targets `host.docker.internal:8001` so the Dockerized backend reaches ACE-Step on the host).
2. Ensure `ACESTEP_BATCH_SIZE=1`, `ACESTEP_THINKING_MODE=false`, `ACESTEP_INIT_LLM=false`, and `ACESTEP_MODEL=acestep-v15-base` remain in `.env`. If you want Flutter running on the host to play the generated MP3s directly (instead of resolving `host.docker.internal` only inside Docker), add `ACESTEP_STREAM_HOST_OVERRIDE=127.0.0.1` so stored stream URLs point to `http://127.0.0.1`.
3. You can bring up the stack manually:
   ```bash
   cd ~/projects/ai-fitness-work-assistant
   docker compose down
   docker compose up -d --build
   docker compose exec -T api alembic upgrade head
   ```
   Alternatively, run `./scripts/start-stack.sh` to automatically wait for ACE-Step’s `/health` endpoint before starting Docker and applying migrations. When you need to stand everything up (ACE-Step + backend + migrations + Flutter hint), use `./scripts/start-all.sh`—it launches ACE-Step in the background, waits for health, kicks off Docker, and prints how to run the Flutter app.
4. Confirm health:
   ```bash
   curl http://127.0.0.1:8000/health
   ```

## 5. Run the Flutter app

```bash
cd mobile_app
flutter clean
flutter pub get
flutter run -d macos
```

- The Music Lab screen now has a slider-limited duration control (30–90s) plus built-in playback. If DOCK refuses to foreground the app, open it manually from Finder or Xcode.
- The app auto-plays ACE-Step streams and provides copy/play controls per task.

## 6. Workflow and tips

1. Register/login through the app to obtain an access token.
2. Use the Music Lab Quick Action to submit prompts like "Focused coding mix with bright pads" with BPM 100 and duration ≤ 90s.
3. Monitor the `ace-step` terminal for any OOM warnings. On the M4 16 GB machine we rely on short durations + `ACESTEP_BATCH_SIZE=1` to avoid Metal failures.
4. Download a completed track using `curl` if you need a local copy:
   ```bash
   curl -Lo ~/Desktop/generated.mp3 "http://127.0.0.1:8001/v1/audio?path=<path from stream_url>"
   open ~/Desktop/generated.mp3
   ```
5. When pushing to other machines, re-run `uv sync --offline` once and start ACE-Step with the same `PYTORCH_MPS_*` overrides.

## 7. Updating and pushing

- Regular Git workflow applies: `git status`, `git add`, `git commit -m "..."`, `git push`.
- Remember to keep both this repo and the `ace-step` repo in sync if you pull fresh commits.

Feel free to copy this markdown to another machine and follow each numbered step to replicate the full environment end-to-end.