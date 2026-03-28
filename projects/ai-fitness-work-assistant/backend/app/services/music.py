from datetime import datetime
from typing import Any, Mapping

from celery import Celery
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.music_task import MusicTask
from app.services.music_pool import store_entry
from app.services.music_providers.factory import get_music_provider

celery_app = Celery("music_worker", broker=settings.redis_url, backend=settings.redis_url)


def _extract_metadata(payload: Mapping[str, Any] | None) -> dict[str, Any]:
    if not payload:
        return {}
    return {
        k: payload.get(k)
        for k in ("mode", "mood", "bpm", "duration_seconds", "pool_name")
        if payload.get(k) is not None
    }


@celery_app.task(name="music.generate")
def generate_music_task(task_id: str, prompt: str, payload: Mapping[str, Any] | None = None):
    provider = get_music_provider()
    result = provider.generate(task_id=task_id, prompt=prompt, metadata=payload)

    engine = create_engine(settings.database_url, pool_pre_ping=True)
    with Session(engine) as db:
        task = db.get(MusicTask, task_id)
        if task:
            task.status = result.status
            task.stream_url = result.stream_url
            task.error_message = result.error_message
            task.completed_at = datetime.utcnow()
            db.commit()
        if result.stream_url:
            metadata = _extract_metadata(payload)
            store_entry(
                db,
                prompt=prompt,
                name=metadata.get("pool_name"),
                stream_url=result.stream_url,
                scenario=metadata.get("mode"),
                mood=metadata.get("mood"),
                bpm=metadata.get("bpm"),
                duration=metadata.get("duration_seconds"),
                tags={metadata.get("mode"), metadata.get("mood")},
            )
            db.commit()
                prompt=prompt,
                name=metadata.get("pool_name") or None,
                stream_url=result.stream_url,
                scenario=metadata.get("mode"),
                mood=metadata.get("mood"),
                bpm=metadata.get("bpm"),
                duration=metadata.get("duration_seconds"),
                tags={metadata.get("mode"), metadata.get("mood")},
            )

    return {
        "task_id": task_id,
        "provider": provider.name,
        "status": result.status,
        "stream_url": result.stream_url,
        "error_message": result.error_message,
        "prompt": prompt,
    }
