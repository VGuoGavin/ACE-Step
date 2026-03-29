from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.music_pool_entry import MusicPoolEntry


@dataclass
class PoolMatch:
    entry: MusicPoolEntry
    distance: float


def _build_score(entry: MusicPoolEntry, scenario: str | None, mood: str | None, bpm: int | None, duration: int | None) -> float:
    score = entry.score
    if scenario and entry.scenario == scenario:
        score += 15
    if mood and entry.mood == mood:
        score += 10
    if bpm is not None and entry.bpm is not None:
        score -= abs(entry.bpm - bpm) * 0.1
    if duration is not None and entry.duration_seconds is not None:
        score -= abs(entry.duration_seconds - duration) * 0.05
    return score


def find_best_entry(
    session: Session,
    scenario: str | None = None,
    mood: str | None = None,
    bpm: int | None = None,
    duration: int | None = None,
    limit: int = 40,
) -> MusicPoolEntry | None:
    entries = session.scalars(
        select(MusicPoolEntry)
        .order_by(MusicPoolEntry.score.desc(), MusicPoolEntry.created_at.desc())
        .limit(limit)
    ).all()
    best: PoolMatch | None = None
    for entry in entries:
        score = _build_score(entry, scenario, mood, bpm, duration)
        if best is None or score > best.distance:
            best = PoolMatch(entry=entry, distance=score)
    return best.entry if best else None


def find_best_entries(
    session: Session,
    scenario: str | None = None,
    mood: str | None = None,
    bpm: int | None = None,
    duration: int | None = None,
    limit: int = 5,
    search_limit: int = 40,
) -> list[MusicPoolEntry]:
    entries = session.scalars(
        select(MusicPoolEntry)
        .order_by(MusicPoolEntry.score.desc(), MusicPoolEntry.created_at.desc())
        .limit(search_limit)
    ).all()
    matches: list[PoolMatch] = []
    for entry in entries:
        score = _build_score(entry, scenario, mood, bpm, duration)
        matches.append(PoolMatch(entry=entry, distance=score))
    matches.sort(key=lambda match: match.distance, reverse=True)
    return [match.entry for match in matches[:limit]]


def store_entry(
    session: Session,
    prompt: str,
    stream_url: str,
    name: str | None = None,
    scenario: str | None = None,
    mood: str | None = None,
    bpm: int | None = None,
    duration: int | None = None,
    tags: Iterable[str] | None = None,
    base_score: float = 10.0,
) -> MusicPoolEntry:
    clean_tags = [tag for tag in (tags or []) if tag]
    entry = MusicPoolEntry(
        prompt=prompt,
        scenario=scenario,
        mood=mood,
        tags=','.join(clean_tags) if clean_tags else None,
        bpm=bpm or 0,
        duration_seconds=duration or 0,
        stream_url=stream_url,
        score=base_score,
    )
    session.add(entry)
    session.flush()
    return entry


def list_pool_entries_for_browse(
    session: Session,
    *,
    scenario: str | None = None,
    mood: str | None = None,
    limit: int = 80,
) -> list[MusicPoolEntry]:
    """Return pool tracks for browsing / in-app playlists (distinct stream_url rows)."""
    stmt = select(MusicPoolEntry).order_by(
        MusicPoolEntry.score.desc(),
        MusicPoolEntry.created_at.desc(),
    )
    if scenario:
        stmt = stmt.where(MusicPoolEntry.scenario == scenario)
    if mood:
        stmt = stmt.where(MusicPoolEntry.mood == mood)
    stmt = stmt.limit(limit)
    return list(session.scalars(stmt).all())


def prune_pool(session: Session, keep: int = 100) -> None:
    entries = session.scalars(
        select(MusicPoolEntry.id).order_by(MusicPoolEntry.score.desc(), MusicPoolEntry.created_at.desc())
    ).all()
    for entry_id in entries[keep:]:
        session.execute(select(MusicPoolEntry).filter_by(id=entry_id).delete())
