#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

ACESTEP_TARGET=${ACESTEP_API_URL:-http://host.docker.internal:8001}
ACESTEP_STREAM_HOST_OVERRIDE=${ACESTEP_STREAM_HOST_OVERRIDE:-127.0.0.1}
HEALTH_URL="${ACESTEP_TARGET%/}/health"

printf "Checking ACE-Step at %s" "$HEALTH_URL"
for ATTEMPT in {1..10}; do
  if curl -fsS "$HEALTH_URL" >/dev/null 2>&1; then
    printf " -> healthy\n"
    break
  fi
  if [[ $ATTEMPT -eq 10 ]]; then
    echo "\nWARNING: ACE-Step is not healthy (still starting?)." >&2
    echo "Please ensure the ACE-Step macOS server is running before continuing." >&2
  else
    printf "."
    sleep 2
  fi
done

echo "Setting stream host override to ${ACESTEP_STREAM_HOST_OVERRIDE}"

docker compose down >/dev/null 2>&1 || true
export ACESTEP_STREAM_HOST_OVERRIDE

echo "Bringing up Docker stack..."
docker compose up -d --build

echo "Applying migrations..."
docker compose exec -T api alembic upgrade head

echo "Stack is ready. FastAPI: http://127.0.0.1:8000, AceStep: $ACESTEP_TARGET"