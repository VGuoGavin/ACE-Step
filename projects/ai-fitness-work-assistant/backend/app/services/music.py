import json
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Mapping

from celery import Celery
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.music_task import MusicTask
from app.services.music_pool import store_entry
from app.services.music_providers.factory import get_music_provider

celery_app = Celery("music_worker", broker=settings.redis_url, backend=settings.redis_url)
RUNTIME_EVALUATION_REPORT_PATH = Path(__file__).resolve().parents[2] / "evaluation_reports.jsonl"


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


FEATURE_TAG_PATTERNS: tuple[tuple[str, str], ...] = (
    (r"\bsynth\b|合成器|电子", "synth"),
    (r"\bdrum\b|鼓|打击", "drums"),
    (r"\bbass\b|低频|低音", "bass"),
    (r"\bcinematic\b|电影|史诗", "cinematic"),
    (r"\bambient\b|氛围|空灵", "ambient"),
    (r"\bvocal\b|人声|歌词", "vocal"),
    (r"\bguitar\b|吉他", "guitar"),
    (r"\bpiano\b|钢琴", "piano"),
    (r"\bbright\b|明亮", "bright"),
    (r"\bdark\b|暗黑|阴沉", "dark"),
    (r"\benergetic\b|高能|爆发", "energetic"),
    (r"\bcalm\b|放松|舒缓", "calm"),
)


def _extract_metadata(payload: Mapping[str, Any] | None) -> dict[str, Any]:
    if not payload:
        return {}
    return {
        k: payload.get(k)
        for k in ("mode", "mood", "bpm", "duration_seconds", "pool_name", "description")
        if payload.get(k) is not None
    }


def _extract_feature_tags(*texts: str | None) -> list[str]:
    corpus = " ".join(text for text in texts if text).lower()
    if not corpus:
        return []
    tags: set[str] = set()
    for pattern, tag in FEATURE_TAG_PATTERNS:
        if re.search(pattern, corpus):
            tags.add(tag)
    return sorted(tags)


def _build_feature_profile(prompt: str, payload: Mapping[str, Any] | None) -> dict[str, Any]:
    metadata = _extract_metadata(payload)
    bpm = metadata.get("bpm")
    intensity = "unknown"
    if isinstance(bpm, int):
        if bpm >= 150:
            intensity = "high"
        elif bpm >= 120:
            intensity = "medium"
        else:
            intensity = "low"

    feature_tags = _extract_feature_tags(
        prompt,
        metadata.get("description"),
        metadata.get("mode"),
        metadata.get("mood"),
    )

    return {
        "scenario": metadata.get("mode"),
        "mood": metadata.get("mood"),
        "bpm": metadata.get("bpm"),
        "duration_seconds": metadata.get("duration_seconds"),
        "intensity": intensity,
        "feature_tags": feature_tags,
        "user_need": metadata.get("description"),
    }


def _extract_librosa_reasons(quality_report: Mapping[str, Any] | None) -> list[str]:
    if not quality_report:
        return []
    for layer in quality_report.get("layers", []):
        if not isinstance(layer, Mapping):
            continue
        librosa = layer.get("librosa")
        if isinstance(librosa, Mapping):
            reasons = librosa.get("reasons")
            if isinstance(reasons, list):
                return [str(item) for item in reasons]
    return []


def _run_runtime_feature_evaluation(
    *,
    stream_url: str,
    prompt: str,
    payload: Mapping[str, Any] | None,
) -> dict[str, Any]:
    try:
        from app.services.evaluation import download_audio, evaluate_audio
    except Exception as exc:
        return {
            "evaluation_passed": None,
            "quality_report": {"error": f"evaluation unavailable: {exc}"},
            "clap_score": None,
            "pann_flags": None,
            "librosa_reasons": [f"evaluation unavailable: {exc}"],
        }

    audio_path: Path | None = None
    try:
        audio_path = download_audio(stream_url)
        passed, quality_report = evaluate_audio(
            audio_path,
            prompt,
            (payload or {}).get("lyrics") if payload else None,
            (payload or {}).get("global_caption") if payload else None,
        )
    except Exception as exc:
        return {
            "evaluation_passed": None,
            "quality_report": {"error": str(exc)},
            "clap_score": None,
            "pann_flags": None,
            "librosa_reasons": [str(exc)],
        }
    finally:
        if audio_path is not None:
            audio_path.unlink(missing_ok=True)

    metrics = quality_report.get("metrics", {}) if isinstance(quality_report, Mapping) else {}
    clap_score = metrics.get("clap_score") if isinstance(metrics, Mapping) else None
    pann_flags = metrics.get("pann_flags") if isinstance(metrics, Mapping) else None
    librosa_reasons = _extract_librosa_reasons(quality_report)

    return {
        "evaluation_passed": bool(passed),
        "quality_report": quality_report,
        "clap_score": clap_score,
        "pann_flags": pann_flags,
        "librosa_reasons": librosa_reasons,
    }


def _append_runtime_evaluation_report(
    *,
    task_id: str,
    prompt: str,
    payload: Mapping[str, Any] | None,
    feature_profile: Mapping[str, Any] | None,
    quality_report: Mapping[str, Any] | None,
    evaluation_passed: bool | None,
    clap_score: float | None,
    pann_flags: Mapping[str, Any] | None,
    librosa_reasons: list[str] | None,
    status: str,
    stream_url: str | None,
    error_message: str | None,
    provider_name: str,
) -> None:
    row = {
        "task_id": task_id,
        "user_need": (payload or {}).get("description") if payload else None,
        "prompt": prompt,
        "mode": (payload or {}).get("mode") if payload else None,
        "mood": (payload or {}).get("mood") if payload else None,
        "bpm": (payload or {}).get("bpm") if payload else None,
        "duration_seconds": (payload or {}).get("duration_seconds") if payload else None,
        "feature_profile": dict(feature_profile or {}),
        "quality_report": dict(quality_report or {}),
        "evaluation_passed": evaluation_passed,
        "clap_score": clap_score,
        "pann_flags": dict(pann_flags or {}),
        "librosa_reasons": list(librosa_reasons or []),
        "provider": provider_name,
        "status": status,
        "stream_url": stream_url,
        "error_message": error_message,
        "created_at": _utc_now().isoformat(),
    }

    RUNTIME_EVALUATION_REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    with RUNTIME_EVALUATION_REPORT_PATH.open("a", encoding="utf-8") as fp:
        fp.write(json.dumps(row, ensure_ascii=False) + "\n")


@celery_app.task(name="music.generate")
def generate_music_task(task_id: str, prompt: str, payload: Mapping[str, Any] | None = None):
    provider = get_music_provider()
    engine = create_engine(settings.database_url, pool_pre_ping=True)

    with Session(engine) as db:
        task = db.get(MusicTask, task_id)
        if task and task.is_cancel_requested:
            task.status = "cancelled"
            task.error_message = "Cancelled before generation started"
            task.completed_at = _utc_now()
            db.commit()
            return {
                "task_id": task_id,
                "provider": provider.name,
                "status": "cancelled",
                "stream_url": None,
                "error_message": task.error_message,
                "prompt": prompt,
            }
        if task:
            task.status = "processing"
            db.commit()

    result = provider.generate(task_id=task_id, prompt=prompt, metadata=payload)
    final_status = result.status
    final_stream_url = result.stream_url
    final_error_message = result.error_message

    with Session(engine) as db:
        task = db.get(MusicTask, task_id)
        if task and task.is_cancel_requested:
            task.status = "cancelled"
            task.error_message = "Cancelled while generation was in progress"
            task.stream_url = None
            task.completed_at = _utc_now()
            db.commit()
            return {
                "task_id": task_id,
                "provider": provider.name,
                "status": "cancelled",
                "stream_url": None,
                "error_message": task.error_message,
                "prompt": prompt,
            }

        if task:
            task.status = result.status
            task.stream_url = result.stream_url
            task.error_message = result.error_message
            task.completed_at = _utc_now()
            db.commit()

        if result.stream_url and result.status == "completed":
            metadata = _extract_metadata(payload)
            feature_profile = _build_feature_profile(prompt, payload)
            runtime_eval = _run_runtime_feature_evaluation(
                stream_url=result.stream_url,
                prompt=prompt,
                payload=payload,
            )

            evaluation_passed = runtime_eval.get("evaluation_passed") is True
            quality_report = runtime_eval.get("quality_report")

            if evaluation_passed:
                tags = {
                    metadata.get("mode"),
                    metadata.get("mood"),
                    "runtime_generated",
                    *feature_profile.get("feature_tags", []),
                }
                store_entry(
                    db,
                    prompt=prompt,
                    name=metadata.get("pool_name") or None,
                    stream_url=result.stream_url,
                    scenario=metadata.get("mode"),
                    mood=metadata.get("mood"),
                    bpm=metadata.get("bpm"),
                    duration=metadata.get("duration_seconds"),
                    tags=tags,
                    evaluation_passed=runtime_eval.get("evaluation_passed"),
                    evaluation_report={
                        "source": "runtime_generation",
                        "feature_profile": feature_profile,
                        "quality_report": quality_report,
                    },
                    clap_score=runtime_eval.get("clap_score"),
                    pann_flags=runtime_eval.get("pann_flags"),
                    librosa_reasons=runtime_eval.get("librosa_reasons"),
                )
                db.commit()
            else:
                reasons = runtime_eval.get("librosa_reasons") or []
                if isinstance(quality_report, Mapping):
                    quality_error = quality_report.get("error")
                    if quality_error:
                        reasons = [*reasons, str(quality_error)]
                deduped_reasons = [str(reason) for reason in dict.fromkeys(reasons)]
                details = f": {'; '.join(deduped_reasons)}" if deduped_reasons else ""
                final_status = "failed"
                final_stream_url = None
                final_error_message = f"Music failed quality evaluation{details}"
                if task:
                    task.status = final_status
                    task.stream_url = final_stream_url
                    task.error_message = final_error_message
                    task.completed_at = _utc_now()
                    db.commit()

            _append_runtime_evaluation_report(
                task_id=task_id,
                prompt=prompt,
                payload=payload,
                feature_profile=feature_profile,
                quality_report=runtime_eval.get("quality_report"),
                evaluation_passed=runtime_eval.get("evaluation_passed"),
                clap_score=runtime_eval.get("clap_score"),
                pann_flags=runtime_eval.get("pann_flags"),
                librosa_reasons=runtime_eval.get("librosa_reasons"),
                status=final_status,
                stream_url=final_stream_url,
                error_message=final_error_message,
                provider_name=provider.name,
            )

    return {
        "task_id": task_id,
        "provider": provider.name,
        "status": final_status,
        "stream_url": final_stream_url,
        "error_message": final_error_message,
        "prompt": prompt,
    }
