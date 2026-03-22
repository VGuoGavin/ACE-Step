#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ACE_STEP_DIR=${ACE_STEP_DIR:-"$HOME/projects/ace-step"}
PYTORCH_ENV="PYTORCH_MPS_HIGH_WATERMARK_RATIO=0.0 PYTORCH_MPS_LOW_WATERMARK_RATIO=0.0"

if [[ ! -d "$ACE_STEP_DIR" ]]; then
  echo "ERROR: ACE-Step directory not found at $ACE_STEP_DIR" >&2
  echo "Set ACE_STEP_DIR or clone https://github.com/ace-step/ACE-Step-1.5.git there." >&2
  exit 1
fi

cd "$ACE_STEP_DIR"
export PATH="$HOME/.local/bin:$PATH"
export PYTORCH_MPS_HIGH_WATERMARK_RATIO=0.0
export PYTORCH_MPS_LOW_WATERMARK_RATIO=0.0
export CHECK_UPDATE=false

if pgrep -f start_api_server_macos.sh >/dev/null; then
  echo "ACE-Step already running. Skipping start." > /dev/stderr
else
  echo "Starting ACE-Step API server (logs: /tmp/ace-step.log)..."
  nohup ./start_api_server_macos.sh > /tmp/ace-step.log 2>&1 &
  sleep 5
fi

cd "$ROOT_DIR"
export ACESTEP_STREAM_HOST_OVERRIDE=127.0.0.1
./scripts/start-stack.sh

echo "If you want to launch the Flutter client, run:"
echo "  cd $ROOT_DIR/mobile_app && flutter run -d macos"
