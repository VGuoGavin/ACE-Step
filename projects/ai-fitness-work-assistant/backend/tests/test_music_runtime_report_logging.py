import json

from sqlalchemy import create_engine
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.db import Base
from app.models.music_pool_entry import MusicPoolEntry
from app.models.music_task import MusicTask
from app.models.user import User
from app.services.music_providers.base import MusicGenerationResult
import app.services.music as music_service


def test_generate_music_task_appends_runtime_report(tmp_path, monkeypatch):
    engine = create_engine(f"sqlite:///{tmp_path / 'runtime-report.db'}")
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        db.add(User(id="u1", email="runtime@example.com", password_hash="x"))
        db.add(
            MusicTask(
                id="task-1",
                user_id="u1",
                status="queued",
                prompt="running prompt",
                provider="acestep",
            )
        )
        db.commit()

    class _FakeProvider:
        name = "acestep"

        def generate(self, task_id, prompt, metadata=None):
            return MusicGenerationResult(
                status="completed",
                stream_url="http://127.0.0.1:8001/v1/audio?path=/tmp/fake.mp3",
                error_message=None,
            )

    report_path = tmp_path / "evaluation_reports.jsonl"

    monkeypatch.setattr(music_service, "create_engine", lambda *args, **kwargs: engine)
    monkeypatch.setattr(music_service, "get_music_provider", lambda: _FakeProvider())
    monkeypatch.setattr(music_service, "RUNTIME_EVALUATION_REPORT_PATH", report_path, raising=False)
    monkeypatch.setattr(
        music_service,
        "_run_runtime_feature_evaluation",
        lambda **_kwargs: {
            "evaluation_passed": True,
            "quality_report": {
                "layers": [
                    {"librosa": {"pass": True, "reasons": []}},
                    {"clap": {"pass": True, "score": 0.77}},
                    {"panns": {"pass": True, "flags": {"speech": 0.01}}},
                ],
                "metrics": {
                    "clap_score": 0.77,
                    "pann_flags": {"speech": 0.01},
                    "tempo": 149.5,
                    "dynamic_range": 9.1,
                },
            },
            "clap_score": 0.77,
            "pann_flags": {"speech": 0.01},
            "librosa_reasons": [],
        },
    )

    music_service.generate_music_task(
        "task-1",
        "Energetic running mix with bright synths and punchy drums",
        {
            "mode": "running",
            "mood": "energetic",
            "bpm": 150,
            "duration_seconds": 60,
            "description": "run hard with bright synth texture",
        },
    )

    assert report_path.exists()
    lines = report_path.read_text(encoding="utf-8").strip().splitlines()
    assert len(lines) == 1

    row = json.loads(lines[0])
    assert row["task_id"] == "task-1"
    assert row["prompt"] == "Energetic running mix with bright synths and punchy drums"
    assert row["status"] == "completed"
    assert row["stream_url"] is not None
    assert row["feature_profile"]["scenario"] == "running"
    assert row["feature_profile"]["mood"] == "energetic"
    assert row["feature_profile"]["feature_tags"]
    assert "synth" in row["feature_profile"]["feature_tags"]
    assert row["quality_report"]["metrics"]["clap_score"] == 0.77
    assert row["clap_score"] == 0.77
    assert row["pann_flags"] == {"speech": 0.01}
    assert row["evaluation_passed"] is True

    with Session(engine) as db:
        pool_entry = db.query(MusicPoolEntry).filter_by(stream_url=row["stream_url"]).one()
        assert pool_entry.evaluation_report is not None
        assert pool_entry.evaluation_report["feature_profile"]["scenario"] == "running"
        assert "synth" in pool_entry.evaluation_report["feature_profile"]["feature_tags"]
        assert pool_entry.evaluation_report["quality_report"]["metrics"]["clap_score"] == 0.77
        assert pool_entry.clap_score == 0.77
        assert pool_entry.pann_flags == {"speech": 0.01}
        assert pool_entry.evaluation_passed is True


def test_generate_music_task_blocks_pool_insert_when_quality_fails(tmp_path, monkeypatch):
    engine = create_engine(f"sqlite:///{tmp_path / 'runtime-report-failed.db'}")
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        db.add(User(id="u1", email="runtime@example.com", password_hash="x"))
        db.add(
            MusicTask(
                id="task-2",
                user_id="u1",
                status="queued",
                prompt="running prompt",
                provider="acestep",
            )
        )
        db.commit()

    class _FakeProvider:
        name = "acestep"

        def generate(self, task_id, prompt, metadata=None):
            return MusicGenerationResult(
                status="completed",
                stream_url="http://127.0.0.1:8001/v1/audio?path=/tmp/should-not-enter-pool.mp3",
                error_message=None,
            )

    report_path = tmp_path / "evaluation_reports.jsonl"

    monkeypatch.setattr(music_service, "create_engine", lambda *args, **kwargs: engine)
    monkeypatch.setattr(music_service, "get_music_provider", lambda: _FakeProvider())
    monkeypatch.setattr(music_service, "RUNTIME_EVALUATION_REPORT_PATH", report_path, raising=False)
    monkeypatch.setattr(
        music_service,
        "_run_runtime_feature_evaluation",
        lambda **_kwargs: {
            "evaluation_passed": False,
            "quality_report": {
                "layers": [
                    {"librosa": {"pass": False, "reasons": ["too much repetition"]}},
                ],
                "metrics": {
                    "clap_score": 0.18,
                    "pann_flags": {"speech": 0.92},
                },
            },
            "clap_score": 0.18,
            "pann_flags": {"speech": 0.92},
            "librosa_reasons": ["too much repetition"],
        },
    )

    result = music_service.generate_music_task(
        "task-2",
        "Running loop with repetitive pattern",
        {
            "mode": "running",
            "mood": "energetic",
            "bpm": 150,
            "duration_seconds": 60,
            "description": "high-energy but repetitive",
        },
    )

    assert result["status"] == "failed"
    assert result["stream_url"] is None
    assert result["error_message"] is not None
    assert "quality" in result["error_message"].lower()

    assert report_path.exists()
    lines = report_path.read_text(encoding="utf-8").strip().splitlines()
    assert len(lines) == 1
    row = json.loads(lines[0])
    assert row["task_id"] == "task-2"
    assert row["status"] == "failed"
    assert row["evaluation_passed"] is False

    with Session(engine) as db:
        task = db.get(MusicTask, "task-2")
        assert task is not None
        assert task.status == "failed"
        assert task.stream_url is None
        assert task.error_message is not None
        assert "quality" in task.error_message.lower()

        pool_count = db.query(func.count(MusicPoolEntry.id)).scalar()
        assert pool_count == 0
