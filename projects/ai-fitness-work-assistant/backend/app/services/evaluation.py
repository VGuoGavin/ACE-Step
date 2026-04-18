from __future__ import annotations

import json
import logging
import os
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import httpx
import librosa
import numpy as np
import torch
from laion_clap import CLAP_Module
from panns_inference import AudioTagging

logger = logging.getLogger(__name__)

@dataclass
class EvaluationConfig:
    min_duration: float = 15.0
    max_duration: float = 120.0
    silence_db: float = 40.0
    max_silence_seconds: float = 1.5
    clip_ratio_threshold: float = 0.002
    rms_min: float = 0.01
    dynamic_range_min: float = 6.0
    repetition_segment_sec: float = 3.0
    repetition_similarity: float = 0.95
    repetition_share_threshold: float = 0.35
    bpm_low: float = 40.0
    bpm_high: float = 160.0
    pann_keywords: tuple[str, ...] = (
        "speech",
        "alarm",
        "ring",
        "vehicle",
        "engine",
        "horn",
        "crowd",
        "noise",
    )
    pann_threshold: float = 0.35
    clap_model_id: int = 1
    use_clap: bool = True
    use_panns: bool = True
    use_librosa: bool = True

CONFIG = EvaluationConfig()


def _download_audio(stream_url: str) -> Path:
    tmp = Path(tempfile.mkstemp(suffix=".mp3")[1])
    with httpx.Client(timeout=120.0) as client:
        resp = client.get(stream_url)
        resp.raise_for_status()
        tmp.write_bytes(resp.content)
    return tmp


class ClapEvaluator:
    _instance: ClapEvaluator | None = None

    def __init__(self):
        self.model = CLAP_Module(device="cpu", amodel="HTSAT-tiny", tmodel="roberta")
        self.model.load_ckpt(model_id=CONFIG.clap_model_id)
        self.device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        self.model.to(self.device)
        self.model.eval()

    @classmethod
    def instance(cls) -> "ClapEvaluator":
        if cls._instance is None:
            cls._instance = ClapEvaluator()
        return cls._instance

    def similarity(self, prompt: str, audio_path: Path) -> float | None:
        audio_embed = torch.from_numpy(
            np.asarray(self.model.get_audio_embedding_from_filelist([str(audio_path)], use_tensor=False))
        )
        text_embed = torch.from_numpy(self.model.get_text_embedding([prompt]))
        audio_norm = torch.nn.functional.normalize(audio_embed, dim=-1)
        text_norm = torch.nn.functional.normalize(text_embed, dim=-1)
        score = torch.nn.functional.cosine_similarity(audio_norm, text_norm, dim=-1)
        return float(score.item())


class PannsEvaluator:
    _instance: PannsEvaluator | None = None

    def __init__(self):
        base = Path(os.getenv("PANN_DATA_DIR", "panns_data")).resolve()
        os.environ["PANN_DATA_DIR"] = str(base)
        os.environ["HOME"] = str(base.parent)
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


def evaluate_librosa(audio_path: Path) -> tuple[bool, list[str], dict[str, Any]]:
    y, sr = librosa.load(audio_path, sr=22050, mono=True)
    metrics: dict[str, Any] = {}
    reasons: list[str] = []
    duration = len(y) / sr
    metrics["duration"] = duration
    if duration < CONFIG.min_duration:
        reasons.append("duration too short")
    if duration > CONFIG.max_duration:
        reasons.append("duration too long")
    splits = librosa.effects.split(y, top_db=CONFIG.silence_db)
    if len(splits):
        start_sec = splits[0][0] / sr
        end_sec = (len(y) - splits[-1][1]) / sr
        if start_sec > CONFIG.max_silence_seconds:
            reasons.append("too much leading silence")
        if end_sec > CONFIG.max_silence_seconds:
            reasons.append("too much trailing silence")
    clip_ratio = float(np.mean(np.abs(y) >= 0.999))
    metrics["clip_ratio"] = clip_ratio
    if clip_ratio > CONFIG.clip_ratio_threshold:
        reasons.append("clipping detected")
    rms = float(np.mean(librosa.feature.rms(y=y)))
    metrics["rms"] = rms
    if rms < CONFIG.rms_min:
        reasons.append("low RMS")
    abs_y = np.abs(y)
    nonzero = abs_y[np.nonzero(abs_y)]
    if nonzero.size:
        dynamic_range = 20 * np.log10(np.max(nonzero) / np.min(nonzero))
    else:
        dynamic_range = 0.0
    metrics["dynamic_range"] = dynamic_range
    if dynamic_range < CONFIG.dynamic_range_min:
        reasons.append("dynamic range too low")
    chunk = int(CONFIG.repetition_segment_sec * sr)
    share = 0.0
    if chunk > 0 and len(y) >= chunk * 2:
        segments = []
        for start in range(0, len(y) - chunk + 1, chunk):
            seg = y[start : start + chunk]
            if len(seg) < chunk:
                continue
            mfcc = librosa.feature.mfcc(y=seg, sr=sr, n_mfcc=13)
            segments.append(np.mean(mfcc, axis=1))
        repeats = 0
        totals = 0
        for i in range(len(segments)):
            for j in range(i + 1, len(segments)):
                totals += 1
                denom = np.linalg.norm(segments[i]) * np.linalg.norm(segments[j])
                if denom == 0:
                    continue
                sim = np.dot(segments[i], segments[j]) / denom
                if sim >= CONFIG.repetition_similarity:
                    repeats += 1
        if totals:
            share = repeats / totals
    metrics["repetition_share"] = share
    if share > CONFIG.repetition_share_threshold:
        reasons.append("too much repetition")
    tempo, _ = librosa.beat.beat_track(y=y, sr=sr)
    metrics["tempo"] = tempo
    if tempo and not (CONFIG.bpm_low <= tempo <= CONFIG.bpm_high):
        reasons.append("unstable tempo")
    passed = len(reasons) == 0
    return passed, reasons, metrics


def evaluate_audio(audio_path: Path, prompt: str, lyrics: str | None, caption: str | None) -> tuple[bool, dict[str, Any]]:
    report: dict[str, Any] = {"layers": [], "metrics": {}}
    ok = True
    if CONFIG.use_librosa:
        passed, reasons, metrics = evaluate_librosa(audio_path)
        report["layers"].append({"librosa": {"pass": passed, "reasons": reasons}})
        report["metrics"].update(metrics)
        if not passed:
            ok = False
    combined = "\n".join(filter(None, [prompt, lyrics, caption]))
    if CONFIG.use_clap and combined:
        try:
            score = ClapEvaluator.instance().similarity(combined, audio_path)
            report["layers"].append({"clap": {"pass": score is not None and score >= 0.36, "score": score}})
            report["metrics"]["clap_score"] = score
            if score is not None and score < 0.36:
                ok = False
        except Exception as exc:
            logger.warning("CLAP similarity failed", exc_info=exc)
            report["layers"].append({"clap": {"pass": False, "score": None, "error": str(exc)}})
            ok = False
    if CONFIG.use_panns:
        passed, flags = PannsEvaluator.instance().predict(audio_path)
        filtered = {label: prob for label, prob in flags.items() if prob >= CONFIG.pann_threshold}
        report["layers"].append({"panns": {"pass": len(filtered) == 0, "flags": filtered}})
        report["metrics"]["pann_flags"] = filtered
        if filtered:
            ok = False
    return bool(ok), report


def download_audio(stream_url: str) -> Path:
    return _download_audio(stream_url)
