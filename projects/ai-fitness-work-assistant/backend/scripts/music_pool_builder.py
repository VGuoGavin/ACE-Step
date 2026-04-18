from __future__ import annotations

import json
import random
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


@dataclass
class UserNeed:
    text: str
    scenario: str
    mood: str
    bpm: int
    duration_seconds: int


SCENARIOS = (
    "warmup",
    "run",
    "strength",
    "hiit",
    "yoga",
    "cycling",
    "dance",
    "recovery",
)

MOODS = (
    "energetic",
    "uplifting",
    "aggressive",
    "focused",
    "calm",
    "cinematic",
    "groovy",
)


def extract_json_object(text: str) -> str:
    stripped = text.strip()

    fenced = re.search(r"```(?:json)?\s*(\{[\s\S]*\})\s*```", stripped, re.IGNORECASE)
    if fenced:
        return fenced.group(1)

    decoder = json.JSONDecoder()
    for idx, ch in enumerate(stripped):
        if ch != "{":
            continue
        try:
            obj, end = decoder.raw_decode(stripped[idx:])
        except json.JSONDecodeError:
            continue
        if isinstance(obj, dict):
            return stripped[idx : idx + end]

    raise ValueError("No JSON object found in model response")


def parse_json_response(text: str) -> dict[str, Any]:
    payload = extract_json_object(text)
    parsed = json.loads(payload)
    if not isinstance(parsed, dict):
        raise ValueError("Expected a JSON object")
    return parsed


def cleanup_artifacts(generated_dir: Path, report_path: Path) -> int:
    generated_dir.mkdir(parents=True, exist_ok=True)
    removed = 0
    for mp3 in generated_dir.glob("*.mp3"):
        mp3.unlink(missing_ok=True)
        removed += 1

    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text("", encoding="utf-8")
    return removed


def random_user_need(rng: random.Random) -> UserNeed:
    scenario = rng.choice(SCENARIOS)
    mood = rng.choice(MOODS)
    bpm = rng.randint(85, 160)
    duration = rng.choice((30, 40, 45, 50, 60, 75, 90))

    variants = {
        "warmup": "需要一段热身音乐，节奏逐渐拉起来，不要太炸。",
        "run": "我要跑步训练，想要稳定推进感和明确节拍。",
        "strength": "今天做力量训练，需要有压迫感和重量感。",
        "hiit": "我要做HIIT，想要高能、短爆发、很抓人的节奏。",
        "yoga": "想做瑜伽拉伸，音乐要平稳、呼吸感强。",
        "cycling": "室内单车课程需要有冲刺和巡航段落变化。",
        "dance": "希望是可以跟着律动的舞动训练音乐。",
        "recovery": "训练后恢复放松，想要舒缓但不无聊。",
    }
    mood_text = {
        "energetic": "整体要有能量感",
        "uplifting": "情绪要积极上扬",
        "aggressive": "风格偏强硬有冲击力",
        "focused": "风格专注克制，少花哨",
        "calm": "氛围要平静一点",
        "cinematic": "希望有一点电影配乐感",
        "groovy": "希望律动感和低频很带感",
    }

    text = (
        f"{variants[scenario]} {mood_text[mood]}，"
        f"目标{bpm} BPM左右，长度大约{duration}秒，尽量适合健身场景循环。"
    )
    return UserNeed(text=text, scenario=scenario, mood=mood, bpm=bpm, duration_seconds=duration)


def normalize_music_spec(data: dict[str, Any], fallback: UserNeed) -> dict[str, Any]:
    prompt = str(data.get("prompt") or "").strip()
    lyrics = str(data.get("lyrics") or "").strip()
    global_caption = str(data.get("global_caption") or "").strip()
    mode = str(data.get("mode") or fallback.scenario).strip().lower()
    mood = str(data.get("mood") or fallback.mood).strip().lower()

    bpm = data.get("bpm", fallback.bpm)
    duration = data.get("duration_seconds", fallback.duration_seconds)
    name = str(data.get("pool_name") or "").strip() or f"seed-{mode}-{mood}-{fallback.bpm}"

    try:
        bpm = int(bpm)
    except (TypeError, ValueError):
        bpm = fallback.bpm

    try:
        duration = int(duration)
    except (TypeError, ValueError):
        duration = fallback.duration_seconds

    if not prompt:
        prompt = (
            f"Fitness instrumental for {mode}, {mood} mood, {bpm} BPM, "
            f"duration {duration}s, clear groove and training momentum."
        )

    return {
        "pool_name": name[:120],
        "mode": mode,
        "mood": mood,
        "bpm": max(60, min(180, bpm)),
        "duration_seconds": max(20, min(120, duration)),
        "prompt": prompt[:512],
        "lyrics": lyrics,
        "global_caption": global_caption[:280] if global_caption else None,
    }


def _to_serializable(obj: Any) -> Any:
    if isinstance(obj, dict):
        return {key: _to_serializable(value) for key, value in obj.items()}
    if isinstance(obj, (list, tuple, set)):
        return [_to_serializable(value) for value in obj]

    # numpy arrays / scalars expose tolist()/item(); keep this helper dependency-light.
    if hasattr(obj, "tolist") and callable(getattr(obj, "tolist")):
        return _to_serializable(obj.tolist())
    if hasattr(obj, "item") and callable(getattr(obj, "item")):
        try:
            return obj.item()
        except Exception:
            return str(obj)

    return obj


def append_jsonl(path: Path, row: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(_to_serializable(row), ensure_ascii=False) + "\n")
