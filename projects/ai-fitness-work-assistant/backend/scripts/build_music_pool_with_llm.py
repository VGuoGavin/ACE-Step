#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import json
import os
import random
import subprocess
import time
from pathlib import Path
from typing import Any

import httpx
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.music_pool_entry import MusicPoolEntry
from app.services.music_pool import find_best_entries, store_entry
from scripts.music_pool_builder import (
    append_jsonl,
    cleanup_artifacts,
    normalize_music_spec,
    parse_json_response,
    random_user_need,
)
from scripts.test_acestep_music import (
    download_audio,
    evaluate_audio,
    extract_stream_url,
    poll_result,
    release_task,
)

ROOT = Path(__file__).resolve().parents[1]
REPORT_PATH = ROOT / "evaluation_reports.jsonl"
GENERATED_DIR = ROOT / "generated_music"


def _tempo_bucket(bpm: int) -> str:
    if bpm < 90:
        return "tempo:slow"
    if bpm < 120:
        return "tempo:mid"
    if bpm < 145:
        return "tempo:fast"
    return "tempo:sprint"


def _duration_bucket(seconds: int) -> str:
    if seconds <= 45:
        return "duration:short"
    if seconds <= 90:
        return "duration:medium"
    return "duration:long"


def _build_seed_tags(spec: dict[str, Any]) -> set[str]:
    mode = str(spec.get("mode") or "unknown").strip().lower()
    mood = str(spec.get("mood") or "unknown").strip().lower()
    bpm = int(spec.get("bpm") or 0)
    duration = int(spec.get("duration_seconds") or 0)
    tags = {
        "llm_seed",
        "source:acestep",
        f"scenario:{mode}",
        f"mood:{mood}",
        f"bpm:{bpm}",
        _tempo_bucket(bpm),
        _duration_bucket(duration),
        mode,
        mood,
    }
    return {tag for tag in tags if tag and not tag.endswith(":unknown")}


def _extract_librosa_reasons(report: dict[str, Any]) -> list[str]:
    for layer in report.get("layers", []):
        if not isinstance(layer, dict):
            continue
        librosa_layer = layer.get("librosa")
        if isinstance(librosa_layer, dict):
            reasons = librosa_layer.get("reasons")
            if isinstance(reasons, list):
                return [str(item) for item in reasons]
    return []


def _build_feature_profile(spec: dict[str, Any], user_need: str) -> dict[str, Any]:
    bpm = int(spec.get("bpm") or 0)
    intensity = "unknown"
    if bpm >= 150:
        intensity = "high"
    elif bpm >= 120:
        intensity = "medium"
    elif bpm > 0:
        intensity = "low"

    feature_tags = sorted(
        {
            str(spec.get("mode") or "").strip().lower(),
            str(spec.get("mood") or "").strip().lower(),
            _tempo_bucket(bpm),
            _duration_bucket(int(spec.get("duration_seconds") or 0)),
        }
        - {"", "unknown"}
    )

    return {
        "scenario": spec.get("mode"),
        "mood": spec.get("mood"),
        "bpm": spec.get("bpm"),
        "duration_seconds": spec.get("duration_seconds"),
        "intensity": intensity,
        "feature_tags": feature_tags,
        "user_need": user_need,
    }


def llm_chat_json(client: httpx.Client, model: str, prompt: str, system: str) -> dict[str, Any]:
    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": system},
            {"role": "user", "content": prompt},
        ],
        "temperature": 0.7,
        "response_format": {"type": "json_object"},
    }
    resp = client.post("/chat/completions", json=payload)
    resp.raise_for_status()
    data = resp.json()
    text = data["choices"][0]["message"]["content"]
    return parse_json_response(text)


def hermes_chat_json(prompt: str, system: str) -> dict[str, Any]:
    full_prompt = (
        f"{system}\n"
        "Return ONLY a JSON object. Do not add explanation, markdown, or code fences.\n"
        f"{prompt}"
    )
    proc = subprocess.run(
        ["hermes", "chat", "-q", full_prompt],
        check=True,
        text=True,
        capture_output=True,
    )
    text = proc.stdout.strip()
    return parse_json_response(text)


def generate_music_spec(client: httpx.Client | None, model: str | None, user_need: str, fallback_need) -> dict[str, Any]:
    system = (
        "You are a professional fitness music prompt engineer and lyricist. "
        "Return ONLY JSON with keys: pool_name,mode,mood,bpm,duration_seconds,prompt,lyrics,global_caption."
    )
    user = (
        "根据用户需求生成ACE-Step可用音乐配置。\n"
        "要求：\n"
        "1) prompt <= 512字符，尽量具体，包含风格、编制、节奏、结构。\n"
        "2) lyrics为可唱文本，允许中文。若用户偏纯音乐可以给简短vocal hook。\n"
        "3) mode/mood/bpm/duration_seconds要与需求一致。\n"
        f"用户需求: {user_need}\n"
    )
    if client is not None and model:
        generated = llm_chat_json(client, model, user, system)
    else:
        generated = hermes_chat_json(user, system)
    return normalize_music_spec(generated, fallback_need)


def demand_to_match_query(client: httpx.Client | None, model: str | None, demand: str) -> dict[str, Any]:
    system = (
        "Extract music retrieval intent for fitness pool. "
        "Return ONLY JSON keys: mode,mood,bpm,duration_seconds."
    )
    user = f"需求文本：{demand}"
    if client is not None and model:
        data = llm_chat_json(client, model, user, system)
    else:
        data = hermes_chat_json(user, system)
    return {
        "mode": str(data.get("mode") or "").strip().lower() or None,
        "mood": str(data.get("mood") or "").strip().lower() or None,
        "bpm": int(data["bpm"]) if str(data.get("bpm", "")).strip() else None,
        "duration_seconds": int(data["duration_seconds"]) if str(data.get("duration_seconds", "")).strip() else None,
    }


def reset_pool_entries(engine) -> int:
    with Session(engine) as db:
        existing = db.query(MusicPoolEntry).count()
        db.query(MusicPoolEntry).delete()
        db.commit()
    return existing


def main() -> None:
    parser = argparse.ArgumentParser(description="LLM-driven ACE-Step pool bootstrapper")
    parser.add_argument("--target", type=int, default=10, help="Target accepted tracks")
    parser.add_argument("--max-attempts", type=int, default=60, help="Max generation attempts")
    parser.add_argument("--seed", type=int, default=None)
    parser.add_argument("--reset", action="store_true", help="Clear old mp3/report/pool before run")
    parser.add_argument("--llm-base-url", default=os.getenv("LLM_BASE_URL") or os.getenv("OPENAI_BASE_URL") or "https://api.openai.com/v1")
    parser.add_argument("--llm-api-key", default=os.getenv("LLM_API_KEY") or os.getenv("OPENAI_API_KEY"))
    parser.add_argument("--llm-model", default=os.getenv("LLM_MODEL") or "gpt-4o-mini")
    args = parser.parse_args()

    use_remote_llm = bool(args.llm_api_key)
    if use_remote_llm:
        print(f"Using remote LLM API: {args.llm_base_url} model={args.llm_model}")
    else:
        print("LLM API key not found; falling back to local `hermes chat -q` for prompt/lyrics generation.")

    rng = random.Random(args.seed)

    if args.reset:
        removed = cleanup_artifacts(GENERATED_DIR, REPORT_PATH)
        print(f"Reset artifacts: removed {removed} mp3 files and cleared {REPORT_PATH.name}")

    engine = create_engine(settings.database_url, pool_pre_ping=True)
    if args.reset:
        cleared_rows = reset_pool_entries(engine)
        print(f"Reset pool entries: removed {cleared_rows} rows")

    headers: dict[str, str] = {}
    if use_remote_llm:
        headers = {"Authorization": f"Bearer {args.llm_api_key}"}
        if "api.openai.com" in args.llm_base_url:
            headers["Content-Type"] = "application/json"

    accepted = 0
    attempts = 0
    seen_prompt_hashes: set[str] = set()

    llm_client: httpx.Client | None = None
    if use_remote_llm:
        llm_client = httpx.Client(base_url=args.llm_base_url.rstrip("/"), headers=headers, timeout=120.0)

    try:
        while accepted < args.target and attempts < args.max_attempts:
            attempts += 1
            need = random_user_need(rng)
            print(f"\n[{attempts}] User need: {need.text}")
            spec = generate_music_spec(llm_client, args.llm_model if use_remote_llm else None, need.text, need)
            prompt_hash = hashlib.sha256(spec["prompt"].encode("utf-8")).hexdigest()
            if prompt_hash in seen_prompt_hashes:
                print("Duplicate prompt signature in this run -> skipped")
                continue
            seen_prompt_hashes.add(prompt_hash)

            job = release_task(
                prompt=spec["prompt"],
                duration=spec["duration_seconds"],
                bpm=spec["bpm"],
                thinking=False,
                lyrics=spec["lyrics"],
                global_caption=spec["global_caption"],
            )
            task_id = job.get("task_id")
            print(f"Submitted ACE-Step task: {task_id}")
            result = poll_result(task_id, timeout=900.0)

            if result.get("status") != 1:
                print(f"Task failed status={result.get('status')}, skipping")
                continue

            stream_url = extract_stream_url(result)
            if not stream_url:
                print("No stream_url found in result, skipping")
                continue

            out_path = download_audio(stream_url, prefix=task_id[:8])
            passed, report = evaluate_audio(out_path, spec["prompt"], spec["lyrics"], spec["global_caption"])

            if not passed:
                append_jsonl(
                    REPORT_PATH,
                    {
                        "task_id": task_id,
                        "user_need": need.text,
                        "prompt": spec["prompt"],
                        "lyrics": spec["lyrics"],
                        "global_caption": spec["global_caption"],
                        "duration": spec["duration_seconds"],
                        "accepted": False,
                        "rejected_reason": "evaluation_failed",
                        "report": report,
                        "created_at": time.strftime("%Y-%m-%d %H:%M:%S"),
                    },
                )
                out_path.unlink(missing_ok=True)
                print("Evaluation failed -> discarded")
                continue

            feature_profile = _build_feature_profile(spec, need.text)
            metrics = report.get("metrics", {}) if isinstance(report, dict) else {}
            clap_score = metrics.get("clap_score") if isinstance(metrics, dict) else None
            pann_flags = metrics.get("pann_flags") if isinstance(metrics, dict) else None
            librosa_reasons = _extract_librosa_reasons(report if isinstance(report, dict) else {})

            with Session(engine) as db:
                store_entry(
                    db,
                    prompt=spec["prompt"],
                    name=spec["pool_name"],
                    stream_url=stream_url,
                    scenario=spec["mode"],
                    mood=spec["mood"],
                    bpm=spec["bpm"],
                    duration=spec["duration_seconds"],
                    tags=_build_seed_tags(spec),
                    base_score=20.0,
                    evaluation_passed=True,
                    evaluation_report={
                        "source": "llm_seed",
                        "feature_profile": feature_profile,
                        "quality_report": report,
                    },
                    clap_score=clap_score,
                    pann_flags=pann_flags,
                    librosa_reasons=librosa_reasons,
                )
                db.commit()

            append_jsonl(
                REPORT_PATH,
                {
                    "task_id": task_id,
                    "user_need": need.text,
                    "prompt": spec["prompt"],
                    "lyrics": spec["lyrics"],
                    "global_caption": spec["global_caption"],
                    "duration": spec["duration_seconds"],
                    "accepted": True,
                    "audio_path": str(out_path.resolve()),
                    "feature_profile": feature_profile,
                    "quality_report": report,
                    "evaluation_passed": True,
                    "clap_score": clap_score,
                    "pann_flags": pann_flags,
                    "librosa_reasons": librosa_reasons,
                    "created_at": time.strftime("%Y-%m-%d %H:%M:%S"),
                },
            )

            accepted += 1
            print(f"Accepted {accepted}/{args.target}: {out_path.name}")

        if accepted < args.target:
            raise RuntimeError(f"Only accepted {accepted}/{args.target} tracks within {attempts} attempts")

        print("\nPool bootstrap complete.")

        # Random demand retrieval smoke test
        probe = random_user_need(rng)
        query = demand_to_match_query(llm_client, args.llm_model if use_remote_llm else None, probe.text)
        print(f"\nRetrieval probe demand: {probe.text}")
        print(f"Retrieval query: {json.dumps(query, ensure_ascii=False)}")
    finally:
        if llm_client is not None:
            llm_client.close()

    with Session(engine) as db:
        matches = find_best_entries(
            db,
            scenario=query["mode"],
            mood=query["mood"],
            bpm=query["bpm"],
            duration=query["duration_seconds"],
            limit=5,
        )

    print("Matched pool entries:")
    for idx, entry in enumerate(matches, start=1):
        print(
            f"  {idx}. name={entry.name} scenario={entry.scenario} mood={entry.mood} "
            f"bpm={entry.bpm} duration={entry.duration_seconds} url={entry.stream_url}"
        )


if __name__ == "__main__":
    main()
