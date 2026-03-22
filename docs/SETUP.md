# ACE-Step 1.5 Setup Guide

These notes describe how to reproduce the ACE-Step API service on any Apple Silicon host so your AFWA backend can consume the music generation API.

1. **Clone the repo** (this repo is now tracked at `git@github.com:VGuoGavin/ACE-Step.git`).
2. **Install the `uv` package manager**:
   ```bash
   curl -LsSf https://astral.sh/uv/install.sh | sh
   ```
3. **Bootstrapping**
   ```bash
   cd ace-step
   export PATH="$HOME/.local/bin:$PATH"
   export PYTORCH_MPS_HIGH_WATERMARK_RATIO=0.0
   export PYTORCH_MPS_LOW_WATERMARK_RATIO=0.0
   uv sync --offline
   ```
   This downloads the DiT + LM checkpoints and ensures any Windows-only wheels (flash-attn) are skipped.
4. **Configure apples-specific env overrides**
   - Edit `.env` to keep the defaults:
     ```text
     PORT=8001
     ACESTEP_MODEL=acestep-v15-base
     ACESTEP_INIT_LLM=false
     ACESTEP_BATCH_SIZE=1
     ```
   - You can also set `ACESTEP_API_KEY` if you want to enforce auth, but the AFWA backend doesn’t require it.
5. **Start the API server**
   ```bash
   CHECK_UPDATE=false ./start_api_server_macos.sh
   ```
   Keep this terminal running while you use the AFWA backend (it serves `http://127.0.0.1:8001`).
6. **Linking with AFWA**
   - Navigate to the AFWA repo (e.g., `~/projects/ai-fitness-work-assistant`).
   - Confirm `.env` uses `ACESTEP_API_URL=http://host.docker.internal:8001` so the Dockerized API can reach the host’s ACE-Step service.

Once ACE-Step is running, you can open the AFWA Music Lab to generate tracks. This doc is versioned inside this repo for easy onboarding on new Macs.
