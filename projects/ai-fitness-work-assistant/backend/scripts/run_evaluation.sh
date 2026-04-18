#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."
source .venv10/bin/activate
./scripts/setup_panns_data.sh
if [ -z "${HF_TOKEN:-}" ]; then
  echo "Warning: HF_TOKEN is not set. Download speeds may be rate-limited or fail."
fi
HF_TOKEN=${HF_TOKEN:-""} ./scripts/test_acestep_music.py "$@"
