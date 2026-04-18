from datetime import datetime, timedelta

from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.api.routes import _related_generated_playlist_items
from app.core.db import Base
from app.models.activity import Activity
from app.models.music_task import MusicTask
from app.models.user import User


def test_related_generated_playlist_items_include_burst_siblings_in_front_order():
    engine = create_engine("sqlite+pysqlite:///:memory:")
    Base.metadata.create_all(bind=engine)

    now = datetime.utcnow()
    with Session(engine) as db:
        db.add(User(id="u1", email="playlist@example.com", password_hash="x"))
        db.add(
            Activity(
                id="a1",
                user_id="u1",
                activity_type="running",
                started_at=now,
            )
        )

        primary = MusicTask(
            id="t-primary",
            user_id="u1",
            activity_id="a1",
            prompt="primary",
            provider="acestep",
            status="queued",
            request_fingerprint="abc123",
        )
        older_sibling = MusicTask(
            id="t-b1",
            user_id="u1",
            activity_id="a1",
            prompt="older sibling",
            provider="acestep",
            status="completed",
            request_fingerprint="abc123:burst:1",
            stream_url="https://example.com/older.mp3",
            completed_at=now - timedelta(seconds=10),
        )
        newer_sibling = MusicTask(
            id="t-b2",
            user_id="u1",
            activity_id="a1",
            prompt="newer sibling",
            provider="acestep",
            status="completed",
            request_fingerprint="abc123:burst:2",
            stream_url="https://example.com/newer.mp3",
            completed_at=now - timedelta(seconds=2),
        )
        unrelated = MusicTask(
            id="t-x",
            user_id="u1",
            activity_id="a1",
            prompt="unrelated",
            provider="acestep",
            status="completed",
            request_fingerprint="other-base",
            stream_url="https://example.com/other.mp3",
            completed_at=now - timedelta(seconds=1),
        )

        db.add_all([primary, older_sibling, newer_sibling, unrelated])
        db.commit()

        items = _related_generated_playlist_items(db, primary)

    urls = [item["stream_url"] for item in items]
    assert urls == [
        "https://example.com/newer.mp3",
        "https://example.com/older.mp3",
    ]
