# Project Archive & One-Click Restart Guide

Generated: 2026-04-19 13:30:46

## 1) Backup artifacts created (local machine)

- Git full-history bundle:
  - `backups/ai-fitness-work-assistant-20260419-133046.bundle`
  - SHA256: `c040af5c3c6ed4f51ee2cd52b2f9de45f8001560270a4e3986a348176636d6ce`
- Full source snapshot (excluding cache folders):
  - `backups/ai-fitness-work-assistant-20260419-133046.tar.gz`
  - SHA256: `d0a61b2505352fc91d4bacee3da8d50a9aca9c8d50a9465d0013d006af2cc5ce`

Excluded from tar.gz to keep backup usable and smaller:
- `.git/`
- `backups/`
- `backend/.cache/`
- `backend/.hermes/`
- `backend/.matplotlib/`

## 2) Remote archive strategy (Git server)

This project is archived to Git remotes using:
- A dedicated freeze branch
- An immutable annotated tag

Recommended refs:
- branch: `archive/20260419-freeze`
- tag: `archive-20260419-freeze`

## 3) One-click restart (later)

From project root:

```bash
./scripts/start-all.sh
```

What it does:
1. Auto-detects ACE-Step directory (`~/.openclaw/workspace/ace-step` preferred)
2. Starts ACE-Step API if not running
3. Verifies health endpoint
4. Starts docker stack (`api/worker/postgres/redis`)
5. Runs DB migrations

If ACE-Step path is custom:

```bash
ACE_STEP_DIR=/your/ace-step/path ./scripts/start-all.sh
```

## 4) Clean restore from bundle (disaster recovery)

```bash
git clone /path/to/ai-fitness-work-assistant-20260419-133046.bundle restored-project
cd restored-project
git checkout archive/20260419-freeze
```

Or inside an empty repo:

```bash
git init
git pull /path/to/ai-fitness-work-assistant-20260419-133046.bundle archive/20260419-freeze
```

## 5) Post-restore verification

```bash
docker compose ps
curl -s http://127.0.0.1:8000/health
```

Expected:
- all compose services healthy/up
- `/health` returns `{ "ok": true }`
