from datetime import datetime, timezone

from sqlalchemy import Boolean, Float, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base


class MusicPoolEntry(Base):
    __tablename__ = "music_pool_entries"

    id: Mapped[int] = mapped_column(primary_key=True)
    prompt: Mapped[str] = mapped_column(Text, nullable=False)
    name: Mapped[str | None] = mapped_column(String(128), nullable=True)
    scenario: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    mood: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    tags: Mapped[str | None] = mapped_column(Text, nullable=True)
    bpm: Mapped[int | None] = mapped_column(index=True)
    duration_seconds: Mapped[int | None] = mapped_column(index=True)
    stream_url: Mapped[str | None] = mapped_column(Text, nullable=False)
    score: Mapped[float] = mapped_column(Float, default=1.0, nullable=False, index=True)
    evaluation_passed: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    evaluation_report: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    clap_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    pann_flags: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    librosa_reasons: Mapped[list[str] | None] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(default=lambda: datetime.now(timezone.utc))
