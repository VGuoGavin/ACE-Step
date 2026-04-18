from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.db import Base
from app.services.music_pool import find_best_entries, store_entry


def test_find_best_entries_does_not_backfill_opposite_mood_when_intent_is_specific():
    engine = create_engine("sqlite+pysqlite:///:memory:")
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        store_entry(
            db,
            prompt="Soft piano for reading",
            stream_url="https://example.com/reading-calm.mp3",
            name="Reading Calm",
            scenario="reading",
            mood="calm",
            bpm=72,
            duration=90,
            base_score=12,
        )
        store_entry(
            db,
            prompt="Aggressive cardio sprint",
            stream_url="https://example.com/running-energetic.mp3",
            name="Sprint Burst",
            scenario="running",
            mood="energized",
            bpm=140,
            duration=90,
            base_score=99,
        )
        store_entry(
            db,
            prompt="Hard workout drive",
            stream_url="https://example.com/workout-driven.mp3",
            name="Gym Drive",
            scenario="workout",
            mood="driven",
            bpm=138,
            duration=90,
            base_score=95,
        )
        db.commit()

        results = find_best_entries(
            db,
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            free_text="quiet reading piano ambient",
            limit=5,
            search_limit=40,
        )

    assert len(results) == 1
    assert results[0].scenario == "reading"
    assert results[0].mood == "calm"
