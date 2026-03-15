#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8000}"
EMAIL="smoke.$RANDOM@example.com"
PASSWORD="secret123"

register_json=$(curl -sS -X POST "$BASE_URL/auth/register" -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")

token=$(python3 - <<'PY' "$register_json"
import json,sys
print(json.loads(sys.argv[1])["access_token"])
PY
)

user_id=$(python3 - <<'PY' "$register_json"
import json,sys
print(json.loads(sys.argv[1])["user_id"])
PY
)

activity_json=$(curl -sS -X POST "$BASE_URL/activities/start" \
  -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
  -d "{\"user_id\":\"$user_id\",\"activity_type\":\"running\"}")

activity_id=$(python3 - <<'PY' "$activity_json"
import json,sys
print(json.loads(sys.argv[1])["activity_id"])
PY
)

curl -sS -X POST "$BASE_URL/activities/stop" \
  -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
  -d "{\"activity_id\":\"$activity_id\",\"duration_seconds\":900,\"distance_km\":2.1}" >/dev/null

curl -sS "$BASE_URL/activities/history?page=1&page_size=5" -H "Authorization: Bearer $token" >/dev/null

curl -sS -X POST "$BASE_URL/music/generate" \
  -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
  -d "{\"user_id\":\"$user_id\",\"mode\":\"working\",\"mood\":\"focused\"}" >/dev/null

curl -sS "$BASE_URL/music/history?page=1&page_size=5" -H "Authorization: Bearer $token" >/dev/null

echo "Smoke test passed against $BASE_URL"
