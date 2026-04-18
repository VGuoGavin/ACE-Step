from __future__ import annotations

from dataclasses import dataclass
import re
from typing import Iterable

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.music_pool_entry import MusicPoolEntry


@dataclass
class PoolMatch:
    entry: MusicPoolEntry
    distance: float


def _normalize_text(value: str | None) -> str:
    if not value:
        return ""
    text = value.strip().lower()
    text = text.replace("_", " ").replace("-", " ")
    return " ".join(text.split())


def _tokenize(value: str | None) -> set[str]:
    text = _normalize_text(value)
    if not text:
        return set()

    raw_tokens = [token for token in re.split(r"[^\w\u4e00-\u9fff]+", text) if token]
    normalized: set[str] = set()

    alias_map = {
        # scenario
        "run": "running",
        "running": "running",
        "jog": "running",
        "cardio": "running",
        "跑步": "running",
        "晨跑": "running",
        "慢跑": "running",
        "warmup": "warmup",
        "热身": "warmup",
        "workout": "training",
        "training": "training",
        "hiit": "training",
        "strength": "training",
        "力量": "training",
        "训练": "training",
        "冲刺": "training",
        "boxing": "boxing",
        "拳击": "boxing",
        "cooldown": "recovery",
        "recovery": "recovery",
        "post": "recovery",
        "stretch": "recovery",
        "yoga": "recovery",
        "拉伸": "recovery",
        "瑜伽": "recovery",
        "恢复": "recovery",
        # mood
        "calm": "calm",
        "relax": "calm",
        "chill": "calm",
        "舒缓": "calm",
        "平静": "calm",
        "放松": "calm",
        "冥想": "calm",
        "energetic": "energetic",
        "energy": "energetic",
        "driving": "energetic",
        "drive": "energetic",
        "高能": "energetic",
        "爆发": "energetic",
        "强烈": "energetic",
        "推进": "energetic",
        "focused": "focused",
        "focus": "focused",
        "专注": "focused",
        # texture
        "drum": "percussive",
        "drums": "percussive",
        "percussive": "percussive",
        "鼓点": "percussive",
        "cinematic": "atmospheric",
        "atmospheric": "atmospheric",
        "电影": "atmospheric",
        "氛围": "atmospheric",
        "电子": "electronic",
        "electronic": "electronic",
    }

    for token in raw_tokens:
        t = token
        if t.endswith("ing") and len(t) > 5:
            t = t[:-3]
        elif t.endswith("ed") and len(t) > 4:
            t = t[:-2]
        normalized.add(alias_map.get(t, t))

    # Chinese prompts often come as contiguous text without spaces. Add
    # phrase-level aliases so style and intent keywords still participate in
    # overlap scoring for free-text matching.
    phrase_aliases = {
        "古风": "gufeng",
        "国风": "gufeng",
        "gufeng": "gufeng",
        "chinese style": "gufeng",
        "chinese traditional": "gufeng",
        "古筝": "guzheng",
        "guzheng": "guzheng",
        "阅读": "reading",
        "安静": "calm",
        "鼓点": "percussive",
    }
    negated_percussive = bool(
        re.search(
            r"((不要|别|避免)\s*(鼓|鼓点|打击乐)|\b(no|without|avoid)\b\s*(drum|drums|beats|percussion))",
            text,
        )
    )
    for phrase, canonical in phrase_aliases.items():
        if phrase in text:
            if canonical == "percussive" and negated_percussive:
                continue
            normalized.add(canonical)
    if negated_percussive:
        normalized.add("no_percussive")
        normalized.discard("percussive")

    return normalized


def _scenario_keywords(value: str | None) -> set[str]:
    tokens = _tokenize(value)
    text = _normalize_text(value)

    # Canonical buckets (supports mixed Chinese/English labels)
    if any(k in text for k in ["running", "run", "jog", "cardio", "晨跑", "跑步"]):
        tokens.update({"running", "cardio", "warmup"})
    if any(k in text for k in ["reading", "study", "focus", "work", "working", "阅读", "专注", "工作"]):
        tokens.update({"focus", "reading"})
    if any(k in text for k in ["workout", "training", "hiit", "strength", "力量", "训练", "冲刺"]):
        tokens.update({"workout", "training", "hiit"})
    if any(k in text for k in ["warmup", "热身"]):
        tokens.add("warmup")
    if any(k in text for k in ["cooldown", "recovery", "post workout", "放松", "恢复", "拉伸", "瑜伽"]):
        tokens.update({"cooldown", "recovery"})

    return tokens


def _mood_keywords(value: str | None) -> set[str]:
    tokens = _tokenize(value)
    text = _normalize_text(value)

    if any(k in text for k in ["calm", "relax", "chill", "舒缓", "平静", "放松", "冥想"]):
        tokens.update({"calm", "relax"})
    if any(k in text for k in ["focus", "focused", "专注"]):
        tokens.add("focus")
    if any(k in text for k in ["energetic", "energy", "high", "drive", "冲刺", "高能", "推进", "鼓点", "爆发"]):
        tokens.update({"energetic", "drive"})
    if any(k in text for k in ["cinematic", "电影", "史诗", "氛围"]):
        tokens.update({"cinematic", "atmospheric"})

    return tokens


def _match_overlap(query_tokens: set[str], entry_tokens: set[str]) -> int:
    if not query_tokens or not entry_tokens:
        return 0
    return len(query_tokens & entry_tokens)


def _entry_token_sets(entry: MusicPoolEntry) -> tuple[set[str], set[str], set[str]]:
    scenario_tokens = _scenario_keywords(entry.scenario)
    mood_tokens = _mood_keywords(entry.mood)
    merged_tokens = scenario_tokens | mood_tokens | _tokenize(entry.tags) | _tokenize(entry.name)
    return scenario_tokens, mood_tokens, merged_tokens


def _is_opposite_mood(query_mood_tokens: set[str], entry_mood_tokens: set[str]) -> bool:
    calm = {"calm", "relax"}
    energetic = {"energetic", "drive"}
    return bool((query_mood_tokens & calm and entry_mood_tokens & energetic) or (query_mood_tokens & energetic and entry_mood_tokens & calm))


def _build_score(
    entry: MusicPoolEntry,
    scenario: str | None,
    mood: str | None,
    bpm: int | None,
    duration: int | None,
    free_text: str | None = None,
) -> float:
    score = float(entry.score)

    query_scenario_tokens = _scenario_keywords(scenario)
    query_mood_tokens = _mood_keywords(mood)

    _, entry_mood_tokens, entry_all_tokens = _entry_token_sets(entry)

    # Scenario matching: exact > semantic overlap, plus strong mismatch penalty
    if scenario:
        overlap = _match_overlap(query_scenario_tokens, entry_all_tokens)
        if _normalize_text(entry.scenario) == _normalize_text(scenario):
            score += 24
        score += min(15, overlap * 5)
        if query_scenario_tokens and overlap == 0:
            score -= 28

    # Mood matching: exact > semantic overlap, plus opposite-mood penalty
    if mood:
        overlap = _match_overlap(query_mood_tokens, entry_all_tokens)
        if _normalize_text(entry.mood) == _normalize_text(mood):
            score += 18
        score += min(14, overlap * 4)
        if query_mood_tokens and overlap == 0:
            score -= 20
        if _is_opposite_mood(query_mood_tokens, entry_mood_tokens):
            score -= 24

    # Numerical proximity with strong out-of-range penalties
    if bpm is not None and entry.bpm is not None:
        bpm_delta = abs(entry.bpm - bpm)
        score -= bpm_delta * 0.45
        if bpm_delta > 30:
            score -= 12

    if duration is not None and entry.duration_seconds is not None:
        dur_delta = abs(entry.duration_seconds - duration)
        score -= dur_delta * 0.25
        if dur_delta > 30:
            score -= 10

    # Free-text relevance from user description/request
    query_text_tokens = _tokenize(free_text)
    if query_text_tokens:
        entry_text_tokens = _tokenize(entry.prompt) | _tokenize(entry.name) | _tokenize(entry.tags) | _tokenize(entry.scenario) | _tokenize(entry.mood)
        text_overlap = _match_overlap(query_text_tokens, entry_text_tokens)
        score += min(18, text_overlap * 2.5)

        # Style fidelity is product-critical for custom requests (e.g. 古风).
        # Give additional weight when style-specific tokens overlap.
        style_tokens = {"gufeng", "guzheng", "cinematic", "ambient", "electronic", "percussive"}
        style_overlap = len((query_text_tokens & style_tokens) & entry_text_tokens)
        score += min(10, style_overlap * 4)

        if "no_percussive" in query_text_tokens and "percussive" in entry_text_tokens:
            score -= 8

        if text_overlap == 0:
            score -= 12

    return score


def find_best_entry(
    session: Session,
    scenario: str | None = None,
    mood: str | None = None,
    bpm: int | None = None,
    duration: int | None = None,
    free_text: str | None = None,
    limit: int = 40,
) -> MusicPoolEntry | None:
    entries = session.scalars(
        select(MusicPoolEntry)
        .order_by(MusicPoolEntry.score.desc(), MusicPoolEntry.created_at.desc())
        .limit(limit)
    ).all()
    best: PoolMatch | None = None
    for entry in entries:
        score = _build_score(entry, scenario, mood, bpm, duration, free_text=free_text)
        if best is None or score > best.distance:
            best = PoolMatch(entry=entry, distance=score)
    return best.entry if best else None


def find_best_entries(
    session: Session,
    scenario: str | None = None,
    mood: str | None = None,
    bpm: int | None = None,
    duration: int | None = None,
    free_text: str | None = None,
    limit: int = 5,
    search_limit: int = 40,
) -> list[MusicPoolEntry]:
    entries = session.scalars(
        select(MusicPoolEntry)
        .order_by(MusicPoolEntry.score.desc(), MusicPoolEntry.created_at.desc())
        .limit(search_limit)
    ).all()

    query_scenario_tokens = _scenario_keywords(scenario)
    query_mood_tokens = _mood_keywords(mood)

    scored: list[tuple[PoolMatch, int, int]] = []
    for entry in entries:
        score = _build_score(entry, scenario, mood, bpm, duration, free_text=free_text)
        _, _, entry_all_tokens = _entry_token_sets(entry)
        scenario_overlap = _match_overlap(query_scenario_tokens, entry_all_tokens)
        mood_overlap = _match_overlap(query_mood_tokens, entry_all_tokens)
        scored.append((PoolMatch(entry=entry, distance=score), scenario_overlap, mood_overlap))

    scored.sort(key=lambda item: item[0].distance, reverse=True)

    # Intent-aware shortlist: when query has scenario/mood intent, only return
    # entries that match the requested intent. Do NOT backfill from unrelated
    # scenarios/moods, otherwise reading playlists get polluted by energetic tracks.
    strict: list[MusicPoolEntry] = []
    for match, scenario_overlap, mood_overlap in scored:
        scenario_ok = True if not query_scenario_tokens else scenario_overlap > 0
        mood_ok = True if not query_mood_tokens else mood_overlap > 0
        if scenario_ok and mood_ok:
            strict.append(match.entry)
            if len(strict) >= limit:
                return strict

    if query_scenario_tokens or query_mood_tokens:
        return strict

    # No intent provided -> generic ranking is acceptable.
    return [match.entry for match, _, _ in scored[:limit]]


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
    evaluation_passed: bool | None = None,
    evaluation_report: dict | None = None,
    clap_score: float | None = None,
    pann_flags: dict | None = None,
    librosa_reasons: list[str] | None = None,
) -> MusicPoolEntry:
    clean_tags = [tag for tag in (tags or []) if tag]

    existing = session.scalars(
        select(MusicPoolEntry).where(
            (MusicPoolEntry.stream_url == stream_url)
            | ((MusicPoolEntry.prompt == prompt) & (MusicPoolEntry.scenario == scenario) & (MusicPoolEntry.mood == mood))
        )
    ).first()
    if existing:
        existing.score = max(existing.score, base_score)
        if clean_tags:
            merged = {
                tag.strip()
                for tag in ((existing.tags or "").split(",") + clean_tags)
                if tag and tag.strip()
            }
            existing.tags = ",".join(sorted(merged)) if merged else None
        if evaluation_report is not None:
            existing.evaluation_report = evaluation_report
        if evaluation_passed is not None:
            existing.evaluation_passed = evaluation_passed
        if clap_score is not None:
            existing.clap_score = clap_score
        if pann_flags is not None:
            existing.pann_flags = pann_flags
        if librosa_reasons is not None:
            existing.librosa_reasons = librosa_reasons
        return existing

    entry = MusicPoolEntry(
        prompt=prompt,
        name=name,
        scenario=scenario,
        mood=mood,
        tags=','.join(clean_tags) if clean_tags else None,
        bpm=bpm or 0,
        duration_seconds=duration or 0,
        stream_url=stream_url,
        score=base_score,
        evaluation_passed=True if evaluation_passed is None else evaluation_passed,
        evaluation_report=evaluation_report,
        clap_score=clap_score,
        pann_flags=pann_flags,
        librosa_reasons=librosa_reasons,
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
