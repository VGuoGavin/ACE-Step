from datetime import datetime

from sqlalchemy import Float, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.db import Base


class MusicPoolEntry(Base):
    __tablename__ = "music_pool_entries"

    id: Mapped[int] = mapped_column(primary_key=True)
    prompt: Mapped[str] = mapped_column(Text)
    name: Mapped[str | None] = mapped_column(String(128), nullable=True)
    scenario: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    mood: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    tags: Mapped[str | None] = mapped_column(Text, nullable=True)
    bpm: Mapped[int | None] = mapped_column(index=True)
    duration_seconds: Mapped[int | None] = mapped_column(index=True)
    stream_url: Mapped[str | None] = mapped_column(Text, nullable=False)
    score: Mapped[float] = mapped_column(Float, default=1.0, nullable=False, index=True)
    created_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)
