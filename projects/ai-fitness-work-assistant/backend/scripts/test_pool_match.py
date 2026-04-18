#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

import httpx
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.services.music_pool import find_best_entries

DEFAULT_DEMANDS = [
    "帮我生成适合跑步的音乐，节奏感强一点的",
]


def load_demands(path: str | None) -> list[str]:
    if not path:
        return DEFAULT_DEMANDS
    p = Path(path)
    if not p.exists():
        raise FileNotFoundError(f"Demand file not found: {p}")
    lines = [line.strip() for line in p.read_text(encoding="utf-8").splitlines()]
    demands = [line for line in lines if line and not line.startswith("#")]
    if not demands:
        raise ValueError(f"No valid demand lines in {p}")
    return demands


def check_url(url: str, timeout: float = 8.0) -> tuple[bool, str]:
    try:
        with httpx.Client(timeout=timeout, follow_redirects=True) as client:
            r = client.head(url)
            if r.status_code in (405, 501):
                r = client.get(url)
            content_type = (r.headers.get("content-type") or "").lower()
            ok = r.status_code == 200 and (
                content_type.startswith("audio/")
                or "application/octet-stream" in content_type
                or url.endswith(".mp3")
            )
            return ok, f"status={r.status_code} content-type={content_type or 'N/A'}"
    except Exception as e:
        return False, f"error={e}"


def _safe_int(value) -> int | None:
    if value is None:
        return None
    text = str(value).strip()
    if not text or text.lower() == "none" or text.lower() == "null":
        return None
    try:
        return int(float(text))
    except Exception:
        return None


def fallback_query_from_text(demand: str) -> dict[str, int | str | None]:
    text = demand.lower()

    bpm = None
    m = re.search(r"(\d{2,3})\s*bpm", text)
    if m:
        bpm = int(m.group(1))

    duration = None
    m2 = re.search(r"(\d{2,3})\s*(秒|s|sec|seconds?)", text)
    if m2:
        duration = int(m2.group(1))

    mode = None
    mood = None

    running_kw = ["running", "run", "jog", "cardio", "晨跑", "跑步", "慢跑"]
    warmup_kw = ["warmup", "warm up", "热身"]
    train_kw = ["hiit", "sprint", "boxing", "strength", "power", "冲刺", "力量", "高强度", "拳击", "训练"]
    cooldown_kw = ["cooldown", "recovery", "stretch", "yoga", "sleep", "meditation", "放松", "拉伸", "瑜伽", "恢复", "冥想", "睡前"]

    has_running = any(k in text for k in running_kw)
    has_boxing_or_strength = any(k in text for k in ["boxing", "拳击", "strength", "力量", "hiit"])

    if any(k in text for k in warmup_kw):
        mode = "warmup"
    elif any(k in text for k in cooldown_kw):
        mode = "cooldown"
    elif has_running and not has_boxing_or_strength:
        # Prefer running profile when request explicitly mentions running.
        mode = "running"
    elif any(k in text for k in train_kw):
        mode = "training"
    elif has_running:
        mode = "running"

    calm_kw = ["calm", "relax", "chill", "low energy", "slow", "舒缓", "平静", "放松", "慢节奏", "低能量", "冥想"]
    energetic_kw = ["energetic", "high energy", "intense", "driving", "punchy", "高能", "强烈", "推进", "鼓点", "爆发", "激烈"]
    focus_kw = ["focus", "study", "work", "专注", "学习", "工作"]
    electronic_kw = ["electronic", "电子"]
    percussive_kw = ["drum", "drums", "鼓点", "percussive"]

    mood_tokens: list[str] = []
    if any(k in text for k in calm_kw):
        mood_tokens.append("calm")
    if any(k in text for k in energetic_kw):
        mood_tokens.append("energetic")
    if any(k in text for k in focus_kw):
        mood_tokens.append("focused")
    if any(k in text for k in electronic_kw):
        mood_tokens.append("electronic")
    if any(k in text for k in percussive_kw):
        mood_tokens.append("percussive")

    if mood_tokens:
        mood = " ".join(dict.fromkeys(mood_tokens))

    # Sensible defaults so queries are rarely empty
    if mode is None:
        mode = "training"
    if mood is None:
        mood = "focused"

    if bpm is None:
        if mood == "energetic":
            bpm = 145
        elif mood == "calm":
            bpm = 95
        else:
            bpm = 120

    if duration is None:
        duration = 60 if mode in {"warmup", "running"} else 90 if mode == "cooldown" else 45

    return {
        "mode": mode,
        "mood": mood,
        "bpm": bpm,
        "duration_seconds": duration,
    }


def get_match_query(demand: str) -> tuple[dict[str, int | str | None], str]:
    # Pure local parsing for pool-match test.
    # Avoid importing generation/evaluation modules (which may trigger heavy model downloads).
    return fallback_query_from_text(demand), "local_rule"


def main() -> None:
    parser = argparse.ArgumentParser(description="Pool matching smoke test for random demands")
    parser.add_argument("--demands-file", default=None, help="Text file with one demand per line")
    parser.add_argument("--top-n", type=int, default=5, help="Top N matches per demand")
    parser.add_argument("--require-min", type=int, default=3, help="Minimum matches required per demand")
    parser.add_argument("--check-url", action="store_true", help="Validate matched stream_url status/content-type")
    args = parser.parse_args()

    demands = load_demands(args.demands_file)

    engine = create_engine(settings.database_url, pool_pre_ping=True)

    failures: list[str] = []
    total_matches = 0

    for idx, demand in enumerate(demands, start=1):
        query, query_source = get_match_query(demand)

        with Session(engine) as db:
            matches = find_best_entries(
                db,
                scenario=query["mode"],
                mood=query["mood"],
                bpm=query["bpm"],
                duration=query["duration_seconds"],
                free_text=demand,
                limit=args.top_n,
            )

            print("=" * 72)
            print(f"[{idx}] demand: {demand}")
            print(f"query_source: {query_source}")
            print(f"query: {json.dumps(query, ensure_ascii=False)}")
            print(f"matched: {len(matches)}")
            print("music_names:", [entry.name for entry in matches])

            if len(matches) < args.require_min:
                failures.append(f"Demand[{idx}] matched {len(matches)} < require_min {args.require_min}")

            seen_urls: set[str] = set()
            for rank, entry in enumerate(matches, start=1):
                url = entry.stream_url or ""
                if not url:
                    failures.append(f"Demand[{idx}] rank[{rank}] empty stream_url")
                if url in seen_urls:
                    failures.append(f"Demand[{idx}] duplicate stream_url at rank[{rank}] => {url}")
                seen_urls.add(url)

                print(
                    f"  {rank}. id={entry.id} name={entry.name} scenario={entry.scenario} "
                    f"mood={entry.mood} bpm={entry.bpm} duration={entry.duration_seconds} url={url}"
                )

                if args.check_url and url:
                    ok, detail = check_url(url)
                    print(f"     url_check: {'OK' if ok else 'FAIL'} ({detail})")
                    if not ok:
                        failures.append(f"Demand[{idx}] rank[{rank}] url_check failed: {detail} url={url}")

            total_matches += len(matches)

    print("\n" + "-" * 72)
    print(f"Demands tested: {len(demands)}")
    print(f"Total matched rows: {total_matches}")

    if failures:
        print("\nFAILURES:")
        for msg in failures:
            print(f"- {msg}")
        sys.exit(1)

    print("All checks passed ✅")


if __name__ == "__main__":
    main()
