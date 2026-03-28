import json
import time
from dataclasses import dataclass
from pathlib import Path
from typing import List

import httpx

POOL_PROMPTS = Path(__file__).resolve().parent / "pool_prompts.json"


@dataclass
class PoolPrompt:
    name: str
    scenario: str
    mood: str
    bpm: int
    duration_seconds: int
    description: str


def load_prompts() -> List[PoolPrompt]:
    data = json.loads(POOL_PROMPTS.read_text())
    return [PoolPrompt(**item) for item in data]


def poll_task(task_id: str, client: httpx.Client, token: str, timeout: int = 600):
    deadline = time.time() + timeout
    headers = {
        "Authorization": f"Bearer {token}",
    }
    while time.time() < deadline:
        resp = client.get(f"/music/tasks/{task_id}", headers=headers)
        resp.raise_for_status()
        body = resp.json()
        status = body.get("status")
        print(f"  task {task_id} status={status}")
        if status == "completed":
            return body
        if status == "failed":
            raise RuntimeError(f"Task {task_id} failed: {body['error_message']}")
        time.sleep(3)
    print(f"  task {task_id} timed out, moving on")
    return None


def _wait_for_health(client: httpx.Client, timeout: int = 240) -> None:
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            resp = client.get("/health")
            status = resp.status_code
            body = resp.json()
            print(f"health {status} {body}")
            if status < 400 and body.get("ok"):
                return
        except httpx.HTTPError as exc:
            print(f"health request failed: {exc}")
        time.sleep(4)
    raise RuntimeError("Backend health check failed")


def seed_pool(base_url: str, token: str, user_id: str, limit: int | None = None):
    prompts = load_prompts()
    if limit:
        prompts = prompts[:limit]
    client = httpx.Client(base_url=base_url.rstrip("/"), timeout=180)
    _wait_for_health(client)
    headers = {
        "Authorization": f"Bearer {token}",
    }
    results = []
    for prompt in prompts:
        payload = {
            "user_id": user_id,
            "mode": prompt.scenario,
            "mood": prompt.mood,
            "instrumental": True,
            "bpm": prompt.bpm,
            "duration_seconds": prompt.duration_seconds,
            "description": f"{prompt.name}: {prompt.description}",
            "pool_name": prompt.name,
        }
        print(f"Generating {prompt.name} (mode={prompt.scenario}, bpm={prompt.bpm})")
        for attempt in range(3):
            try:
                res = client.post("/music/generate", json=payload, headers=headers)
                break
            except httpx.ReadTimeout:
                print(f"  timeout on {prompt.name}, retry {attempt + 1}")
                res = None
        if res is None:
            raise RuntimeError(f"Timed out generating {prompt.name}")
        if res.status_code >= 400:
            print(f"  failed {prompt.name} -> {res.status_code} {res.text}")
            res.raise_for_status()
        body = res.json()
        if body.get("from_pool") and body.get("pool_entry"):
            print(f"  served from pool: {body['pool_entry']['stream_url']}")
            results.append((prompt.name, body["pool_entry"]["stream_url"]))
            continue
        task_id = body["task_id"]
        task_info = poll_task(task_id, client, token)
        if task_info:
            results.append((prompt.name, task_info["stream_url"]))
            print(f"  completed {prompt.name} -> {task_info['stream_url']}")
        else:
            print(f"  timed out {prompt.name}, no stream recorded")
    return results


def main():
    import argparse

    parser = argparse.ArgumentParser(description="Seed the ACE-Step music pool")
    parser.add_argument("--base-url", default="http://127.0.0.1:8000")
    parser.add_argument("--token", required=True)
    parser.add_argument("--user", required=True)
    parser.add_argument("--limit", type=int, default=None)
    args = parser.parse_args()

    seed_pool(args.base_url, args.token, args.user, limit=args.limit)


if __name__ == "__main__":
    main()
