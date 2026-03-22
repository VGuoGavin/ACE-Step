from datetime import datetime
from typing import Any, Mapping

from celery import Celery
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.music_task import MusicTask
from app.services.music_providers.factory import get_music_provider

celery_app = Celery("music_worker", broker=settings.redis_url, backend=settings.redis_url)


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

    return {
        "task_id": task_id,
        "provider": provider.name,
        "status": result.status,
        "stream_url": result.stream_url,
        "error_message": result.error_message,
        "prompt": prompt,
    }
