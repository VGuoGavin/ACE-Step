from celery import Celery
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.music_task import MusicTask

celery_app = Celery("music_worker", broker=settings.redis_url, backend=settings.redis_url)


@celery_app.task(name="music.generate")
def generate_music_task(task_id: str, prompt: str):
    # TODO: integrate fal.ai / Replicate / self-hosted ACE-Step
    stream_url = f"https://example.com/generated/{task_id}.mp3"

    engine = create_engine(settings.database_url, pool_pre_ping=True)
    with Session(engine) as db:
        task = db.get(MusicTask, task_id)
        if task:
            task.status = "completed"
            task.stream_url = stream_url
            db.commit()

    return {
        "task_id": task_id,
        "status": "completed",
        "stream_url": stream_url,
        "prompt": prompt,
    }
