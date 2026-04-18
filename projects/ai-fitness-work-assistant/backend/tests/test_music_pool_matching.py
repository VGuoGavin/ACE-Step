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


def test_find_best_entries_prefers_gufeng_style_for_chinese_free_text_query():
    engine = create_engine("sqlite+pysqlite:///:memory:")
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        store_entry(
            db,
            prompt="Soft piano for reading",
            stream_url="https://example.com/reading-generic.mp3",
            name="Reading Generic",
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            tags=["reading", "calm", "piano"],
            base_score=15,
        )
        store_entry(
            db,
            prompt="GuZheng ancient chinese style for reading",
            stream_url="https://example.com/reading-gufeng.mp3",
            name="Reading GuFeng",
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            tags=["reading", "calm", "gufeng", "guzheng"],
            base_score=12,
        )
        db.commit()

        results = find_best_entries(
            db,
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            free_text="古风安静阅读，不要鼓点太重",
            limit=2,
            search_limit=20,
        )

    assert len(results) == 2
    assert results[0].stream_url == "https://example.com/reading-gufeng.mp3"


def test_find_best_entries_respects_negated_percussion_intent_in_free_text():
    engine = create_engine("sqlite+pysqlite:///:memory:")
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        store_entry(
            db,
            prompt="Ancient guzheng with soft ambient texture",
            stream_url="https://example.com/reading-gufeng-soft.mp3",
            name="Reading GuFeng Soft",
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            tags=["reading", "calm", "gufeng", "guzheng", "ambient"],
            base_score=12,
        )
        store_entry(
            db,
            prompt="Ancient guzheng with heavy drum hits",
            stream_url="https://example.com/reading-gufeng-drums.mp3",
            name="Reading GuFeng Drums",
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            tags=["reading", "calm", "gufeng", "guzheng", "percussive", "drums"],
            base_score=12,
        )
        db.commit()

        zh_results = find_best_entries(
            db,
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            free_text="古风安静阅读，不要鼓点太重",
            limit=2,
            search_limit=20,
        )
        en_results = find_best_entries(
            db,
            scenario="reading",
            mood="calm",
            bpm=70,
            duration=90,
            free_text="calm reading gufeng, no drums please",
            limit=2,
            search_limit=20,
        )

    assert len(zh_results) == 2
    assert zh_results[0].stream_url == "https://example.com/reading-gufeng-soft.mp3"
    assert len(en_results) == 2
    assert en_results[0].stream_url == "https://example.com/reading-gufeng-soft.mp3"
