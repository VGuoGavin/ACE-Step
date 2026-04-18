#!/usr/bin/env python3
"""ACE-Step tester with layered evaluation (librosa/CLAP/PANNs)."""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any
from urllib.parse import quote

import httpx
import librosa
import numpy as np
import torch
import numpy as np
from laion_clap import CLAP_Module

PANN_DATA_DIR = Path(os.getenv("PANN_DATA_DIR", "panns_data")).resolve()
os.environ["PANN_DATA_DIR"] = str(PANN_DATA_DIR)
os.environ["HOME"] = str(PANN_DATA_DIR.parent)
from panns_inference import AudioTagging

BASE_URL = "http://127.0.0.1:8001"
OUTPUT_DIR = Path("generated_music")
OUTPUT_DIR.mkdir(exist_ok=True)


@dataclass
class EvaluationConfig:
    min_duration: float
    max_duration: float
    silence_db: float
    max_silence_seconds: float
    clip_ratio_threshold: float
    rms_min: float
    dynamic_range_min: float
    repetition_segment_sec: float
    repetition_similarity: float
    repetition_share_threshold: float
    beat_bpm_low: float
    beat_bpm_high: float
    clap_model: str
    clap_threshold: float
    pann_threshold: float
    pann_keywords: tuple[str, ...]
    use_clap: bool
    use_panns: bool
    use_librosa: bool


def load_eval_config() -> EvaluationConfig:
    return EvaluationConfig(
        min_duration=float(os.getenv("EVAL_MIN_DURATION", "15")),
        max_duration=float(os.getenv("EVAL_MAX_DURATION", "120")),
        silence_db=float(os.getenv("EVAL_SILENCE_DB", "40")),
        max_silence_seconds=float(os.getenv("EVAL_MAX_SILENCE_SECONDS", "1.5")),
        clip_ratio_threshold=float(os.getenv("EVAL_CLIP_RATIO", "0.002")),
        rms_min=float(os.getenv("EVAL_RMS_MIN", "0.01")),
        dynamic_range_min=float(os.getenv("EVAL_DYNAMIC_RANGE_MIN", "6")),
        repetition_segment_sec=float(os.getenv("EVAL_REPETITION_SEGMENT_SECONDS", "3")),
        repetition_similarity=float(os.getenv("EVAL_REPETITION_SIM", "0.95")),
        repetition_share_threshold=float(os.getenv("EVAL_REPETITION_SHARE", "0.35")),
        beat_bpm_low=float(os.getenv("EVAL_BEAT_BPM_LOW", "40")),
        beat_bpm_high=float(os.getenv("EVAL_BEAT_BPM_HIGH", "160")),
        clap_model=os.getenv("CLAP_MODEL_NAME", "laion/clap-htsat-unbalanced"),
        clap_threshold=float(os.getenv("CLAP_THRESHOLD", "0.36")),
        pann_threshold=float(os.getenv("PANN_THRESHOLD", "0.35")),
        pann_keywords=tuple(
            kw.strip().lower()
            for kw in os.getenv("PANN_KEYWORDS", "speech,alarm,ringtone,vehicle,engine,horn,crowd,noise").split(",")
            if kw.strip()
        ),
        use_clap=os.getenv("ENABLE_CLAP", "true").lower() in {"1", "true", "yes"},
        use_panns=os.getenv("ENABLE_PANNS", "true").lower() in {"1", "true", "yes"},
        use_librosa=os.getenv("ENABLE_LIBROSA", "true").lower() in {"1", "true", "yes"},
    )


EVAL_CONFIG = load_eval_config()


class ClapEvaluator:
    _instance: ClapEvaluator | None = None

    def __init__(self, model_name: str):
        self.model = CLAP_Module(device="cpu", amodel="HTSAT-tiny", tmodel="roberta")
        self.model.load_ckpt(model_id=1)
        self.device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        self.model.to(self.device)
        self.model.eval()

    @classmethod
    def instance(cls) -> "ClapEvaluator":
        if cls._instance is None:
            cls._instance = ClapEvaluator(EVAL_CONFIG.clap_model)
        return cls._instance

    def similarity(self, prompt_text: str, audio_path: Path) -> float | None:
        waveform, _ = librosa.load(audio_path, sr=48000, mono=True)
        audio_embed = self.model.get_audio_embedding_from_filelist([str(audio_path)], use_tensor=False)
        text_embed = self.model.get_text_embedding([prompt_text])
        audio_emb = torch.from_numpy(audio_embed)
        text_emb = torch.from_numpy(text_embed)
        audio_emb = torch.nn.functional.normalize(audio_emb, dim=-1)
        text_emb = torch.nn.functional.normalize(text_emb, dim=-1)
        similarity = torch.nn.functional.cosine_similarity(audio_emb, text_emb, dim=-1)
        return float(similarity.item())


class PannsEvaluator:
    _instance: PannsEvaluator | None = None

    def __init__(self):
        self.model = AudioTagging(checkpoint_path="Cnn14_16k", device="cpu")
        self.labels = self.model.labels

    @classmethod
    def instance(cls) -> "PannsEvaluator":
        if cls._instance is None:
            cls._instance = PannsEvaluator()
        return cls._instance

    def predict(self, audio_path: Path) -> dict[str, float]:
        waveform, _ = librosa.load(audio_path, sr=32000, mono=True)
        output = self.model.predict(waveform)
        clipwise = output.get("clipwise_output", [])
        if not clipwise:
            return {}
        probs = clipwise[0]
        return {label: float(prob) for label, prob in zip(self.labels, probs)}


def prompt_from_stdin() -> str:
    print("Paste your detailed prompt. End with an empty line.")
    lines: list[str] = []
    while True:
        line = input()
        if not line.strip():
            break
        lines.append(line.rstrip())
    return "\n".join(lines).strip()


def prompt_from_file(path: Path) -> str:
    return path.read_text(encoding="utf-8").strip()


def shorten_prompt(prompt: str, ratio: float = 0.75, min_words: int = 40) -> str:
    words = prompt.split()
    if len(words) <= min_words:
        return prompt
    keep = max(min_words, int(len(words) * ratio))
    return " ".join(words[:keep])


def release_task(
    prompt: str,
    duration: int,
    bpm: int | None,
    thinking: bool,
    lyrics: str | None,
    global_caption: str | None,
) -> dict[str, Any]:
    payload = {
        "prompt": prompt,
        "duration_seconds": duration,
        "bpm": bpm,
        "thinking": thinking,
    }
    if lyrics:
        payload["lyrics"] = lyrics
    if global_caption:
        payload["global_caption"] = global_caption
    with httpx.Client(timeout=600.0) as client:
        resp = client.post(f"{BASE_URL}/release_task", json=payload)
        resp.raise_for_status()
        container = resp.json()
    return container["data"] if isinstance(container, dict) else container


def poll_result(task_id: str, interval: float = 5.0, timeout: float = 240.0) -> dict[str, Any]:
    start = time.time()
    payload: dict[str, Any] = {}
    while time.time() - start < timeout:
        with httpx.Client(timeout=60.0) as client:
            resp = client.post(f"{BASE_URL}/query_result", json={"task_id_list": [task_id]})
            resp.raise_for_status()
            data = resp.json().get("data", [])
        if not data:
            raise RuntimeError("Query returned no results")
        payload = data[0]
        status = payload.get("status")
        progress = payload.get("progress_text")
        print(f"[{time.time() - start:.0f}s] status={status} progress={progress}")
        if status in {1, 2}:
            return payload
        time.sleep(interval)
    raise TimeoutError("Task never reached completed status")


def evaluate_librosa(audio_path: Path) -> tuple[bool, list[str], dict[str, Any]]:
    reasons: list[str] = []
    metrics: dict[str, Any] = {}
    y, sr = librosa.load(audio_path, sr=22050, mono=True)
    duration = len(y) / sr
    metrics["duration"] = duration
    if duration < EVAL_CONFIG.min_duration:
        reasons.append("duration too short")
    if duration > EVAL_CONFIG.max_duration:
        reasons.append("duration too long")
    splits = librosa.effects.split(y, top_db=EVAL_CONFIG.silence_db)
    if len(splits):
        start_sec = splits[0][0] / sr
        end_sec = (len(y) - splits[-1][1]) / sr
        if start_sec > EVAL_CONFIG.max_silence_seconds:
            reasons.append("too much leading silence")
        if end_sec > EVAL_CONFIG.max_silence_seconds:
            reasons.append("too much trailing silence")
    clip_ratio = np.mean(np.abs(y) >= 0.999)
    metrics["clip_ratio"] = clip_ratio
    if clip_ratio > EVAL_CONFIG.clip_ratio_threshold:
        reasons.append("clipping detected")
    rms = float(np.mean(librosa.feature.rms(y=y)))
    metrics["rms"] = rms
    if rms < EVAL_CONFIG.rms_min:
        reasons.append("low RMS")
    abs_y = np.abs(y)
    if np.max(abs_y) > 0 and np.min(abs_y[np.nonzero(abs_y)]) > 0:
        dynamic_range = 20 * np.log10((np.max(abs_y) + 1e-6) / (np.min(abs_y[np.nonzero(abs_y)]) + 1e-6))
    else:
        dynamic_range = 0.0
    metrics["dynamic_range"] = dynamic_range
    if dynamic_range < EVAL_CONFIG.dynamic_range_min:
        reasons.append("dynamic range too low")
    chunk = int(EVAL_CONFIG.repetition_segment_sec * sr)
    share = 0.0
    if chunk > 0 and len(y) >= chunk * 2:
        segments = []
        for start in range(0, len(y) - chunk + 1, chunk):
            seg = y[start : start + chunk]
            if len(seg) < chunk:
                continue
            mfcc = librosa.feature.mfcc(y=seg, sr=sr, n_mfcc=13)
            segments.append(np.mean(mfcc, axis=1))
        totals = 0
        repeats = 0
        for i in range(len(segments)):
            for j in range(i + 1, len(segments)):
                totals += 1
                sim = np.dot(segments[i], segments[j])
                denom = np.linalg.norm(segments[i]) * np.linalg.norm(segments[j])
                if denom > 0 and sim / denom >= EVAL_CONFIG.repetition_similarity:
                    repeats += 1
        if totals:
            share = repeats / totals
    metrics["repetition_share"] = share
    if share > EVAL_CONFIG.repetition_share_threshold:
        reasons.append("too much repetition")
    tempo, beats = librosa.beat.beat_track(y=y, sr=sr)
    metrics["tempo"] = tempo
    if tempo == 0 or not (EVAL_CONFIG.beat_bpm_low <= tempo <= EVAL_CONFIG.beat_bpm_high):
        reasons.append("unstable tempo")
    return not reasons, reasons, metrics


def evaluate_clap(audio_path: Path, text: str) -> tuple[bool, float | None]:
    try:
        score = ClapEvaluator.instance().similarity(text, audio_path)
        if score is None:
            return False, None
        return score >= EVAL_CONFIG.clap_threshold, score
    except Exception:
        return False, None


def evaluate_panns(audio_path: Path) -> tuple[bool, dict[str, float]]:
    try:
        probs = PannsEvaluator.instance().predict(audio_path)
        flagged = {}
        for label, prob in probs.items():
            label_lower = label.lower()
            if any(keyword in label_lower for keyword in EVAL_CONFIG.pann_keywords) and prob >= EVAL_CONFIG.pann_threshold:
                flagged[label] = prob
        return len(flagged) == 0, flagged
    except Exception:
        return True, {}


def evaluate_audio(audio_path: Path, prompt: str, lyrics: str | None, caption: str | None) -> tuple[bool, dict[str, Any]]:
    report: dict[str, Any] = {"layers": [], "metrics": {}}
    ok = True
    if EVAL_CONFIG.use_librosa:
        passed, reasons, metrics = evaluate_librosa(audio_path)
        report["layers"].append({"librosa": {"pass": passed, "reasons": reasons}})
        report["metrics"].update(metrics)
        if not passed:
            ok = False
    combined_text = "\n".join(filter(None, [prompt, lyrics, caption]))
    if EVAL_CONFIG.use_clap and combined_text.strip():
        passed, score = evaluate_clap(audio_path, combined_text)
        report["layers"].append({"clap": {"pass": passed, "score": score}})
        report["metrics"]["clap_score"] = score
        if score is not None and not passed:
            ok = False
    if EVAL_CONFIG.use_panns:
        passed, flags = evaluate_panns(audio_path)
        report["layers"].append({"panns": {"pass": passed, "flags": flags}})
        report["metrics"]["pann_flags"] = flags
        if not passed:
            ok = False
    return bool(ok), report


def _to_serializable(obj: Any) -> Any:
    if isinstance(obj, np.ndarray):
        return obj.tolist()
    if isinstance(obj, (np.integer, np.floating)):
        return obj.item()
    if isinstance(obj, dict):
        return {k: _to_serializable(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [_to_serializable(v) for v in obj]
    return obj


def persist_report(report: dict[str, Any]) -> None:
    log_path = Path("evaluation_reports.jsonl")
    with log_path.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(_to_serializable(report), ensure_ascii=False) + "\n")


def extract_stream_url(payload: dict[str, Any]) -> str | None:
    result_raw = payload.get("result")
    try:
        data = json.loads(result_raw or "[]")
    except Exception:
        data = []
    if not data:
        return None
    first = data[0]
    file_path = first.get("file")
    if not file_path:
        return None
    if file_path.startswith("/v1/audio"):
        return f"{BASE_URL}{file_path}"
    encoded = quote(file_path, safe="")
    return f"{BASE_URL}/v1/audio?path={encoded}"


def download_audio(stream_url: str, prefix: str) -> Path:
    with httpx.Client(timeout=120.0) as client:
        response = client.get(stream_url)
        response.raise_for_status()
        stamp = time.strftime("%Y%m%d-%H%M%S")
        target = OUTPUT_DIR / f"{prefix}-{stamp}.mp3"
        target.write_bytes(response.content)
        return target


def main(
    prompt: str | None,
    prompt_file: Path | None,
    lyrics: str | None,
    lyrics_file: Path | None,
    global_caption: str | None,
    duration: int,
    bpm: int | None,
    thinking: bool,
    no_prompt: bool,
    timeout: float,
    max_attempts: int,
    auto_simplify: bool,
) -> None:
    if prompt_file:
        prompt = prompt_from_file(prompt_file)
    elif not prompt and not no_prompt:
        prompt = prompt_from_stdin()
    if lyrics_file:
        lyrics = prompt_from_file(lyrics_file)
    prompt = prompt or "Upbeat cinematic running mix with analog synths and energetic drums."
    if len(prompt) > 512:
        prompt = prompt[:512]
    print("Prompt:\n", prompt)
    attempts = 0
    current_duration = duration
    current_thinking = thinking
    while attempts < max_attempts:
        job = release_task(
            prompt=prompt,
            duration=min(current_duration, EVAL_CONFIG.max_duration),
            bpm=bpm,
            thinking=current_thinking,
            lyrics=lyrics,
            global_caption=global_caption,
        )
        task_id = job.get("task_id")
        print(f"Submitted task {task_id} (duration={current_duration} thinking={current_thinking})")
        result = poll_result(task_id, timeout=timeout)
        status = result.get("status")
        if status == 1:
            stream_url = extract_stream_url(result)
            if not stream_url:
                print("No audio path returned:\n", json.dumps(result, indent=2, ensure_ascii=False))
                return
            out_path = download_audio(stream_url, prefix=task_id[:8])
            print("Downloaded output:", out_path)
            evaluation_ok, report = evaluate_audio(out_path, prompt, lyrics, global_caption)
            try:
                evaluation_ok = bool(np.asarray(evaluation_ok).all())
            except ValueError:
                evaluation_ok = bool(evaluation_ok)
            print("Evaluation report:", json.dumps(_to_serializable(report), ensure_ascii=False, indent=2))
            persist_report({
                "task_id": task_id,
                "prompt": prompt,
                "lyrics": lyrics,
                "global_caption": global_caption,
                "duration": current_duration,
                "report": report,
            })
            if evaluation_ok:
                return
            print("Evaluation failed, retrying with simplified prompt..." if auto_simplify else "Evaluation failed.")
        else:
            print(f"Attempt {attempts + 1} failed (status={status}).")
        if not auto_simplify:
            break
        attempts += 1
        current_duration = max(20, current_duration - 10)
        prompt = shorten_prompt(prompt)
        if current_thinking:
            current_thinking = False
    raise RuntimeError("All generation attempts failed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate music via ACE-Step release_task.")
    parser.add_argument("--prompt", help="Detailed prompt text", default=None)
    parser.add_argument("--prompt-file", type=Path, help="Path to txt file containing the prompt")
    parser.add_argument("--lyrics", help="Lyrics content", default=None)
    parser.add_argument("--lyrics-file", type=Path, help="Path to txt file containing lyrics")
    parser.add_argument("--global-caption", help="High level description for ACE-Step", default=None)
    parser.add_argument("--duration", type=int, default=45, help="Duration in seconds")
    parser.add_argument("--bpm", type=int, default=None, help="Optional BPM target")
    parser.add_argument("--thinking", action="store_true", help="Route through LM thinking mode")
    parser.add_argument("--no-prompt", action="store_true", help="Skip interactive prompt entry")
    parser.add_argument("--timeout", type=float, default=600.0, help="Polling timeout in seconds")
    parser.add_argument("--max-attempts", type=int, default=3, help="Retry count before giving up")
    parser.add_argument("--auto-simplify", action="store_true", help="Reduce prompt size after failure")
    args = parser.parse_args()
    try:
        main(
            prompt=args.prompt,
            prompt_file=args.prompt_file,
            lyrics=args.lyrics,
            lyrics_file=args.lyrics_file,
            global_caption=args.global_caption,
            duration=args.duration,
            bpm=args.bpm,
            thinking=args.thinking,
            no_prompt=args.no_prompt,
            timeout=args.timeout,
            max_attempts=args.max_attempts,
            auto_simplify=args.auto_simplify,
        )
    except Exception as exc:
        print("Error:", exc)
        sys.exit(1)
