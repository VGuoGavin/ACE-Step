import hashlib
import json
import logging
import os
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse
from uuid import uuid4

from fastapi import APIRouter, Depends, Header, HTTPException, Query
from fastapi.responses import FileResponse
from sqlalchemy import and_, desc
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.security import (
    create_access_token,
    decode_access_token,
    hash_password,
    needs_rehash,
    verify_password,
)
from app.models.activity import Activity
from app.models.music_task import MusicTask
from app.models.user import User
from app.schemas.activity import ActivityStartRequest, ActivityStopRequest, MusicGenerateRequest
from app.schemas.auth import AuthResponse, LoginRequest, RegisterRequest
from app.schemas.music import MusicGenerateResponse, MusicPoolEntrySchema
from app.services.music import generate_music_task
from app.services.music_pool import find_best_entries, list_pool_entries_for_browse
from app.services.music_providers.factory import get_music_provider

router = APIRouter()
logger = logging.getLogger(__name__)
PLAYLIST_TARGET_SIZE = 20
BURST_REFILL_MAX_TASKS = 5
ACESTEP_BURST_REFILL_MAX_TASKS = int(
    os.getenv("ACESTEP_BURST_REFILL_MAX_TASKS", "1")
)
POOL_FORCE_GENERATION_WHEN_FULL = os.getenv(
    "POOL_FORCE_GENERATION_WHEN_FULL",
    "true",
).strip().lower() in {"1", "true", "yes", "on"}
GENERATED_MUSIC_DIR = Path(__file__).resolve().parents[2] / "generated_music"
ACESTEP_AUDIO_CACHE_DIR = Path(
    os.getenv(
        "ACESTEP_AUDIO_CACHE_DIR",
        "~/.openclaw/workspace/ace-step/.cache/acestep/tmp/api_audio",
    )
).expanduser()


def _resolve_audio_roots() -> tuple[Path, Path | None]:
    generated_root = GENERATED_MUSIC_DIR.resolve()
    ace_step_root: Path | None = None
    try:
        ace_step_root = ACESTEP_AUDIO_CACHE_DIR.resolve()
    except FileNotFoundError:
        ace_step_root = None
    return generated_root, ace_step_root


def _resolve_stream_file_path(stream_url: str) -> Path | None:
    try:
        parsed = urlparse(stream_url)
    except Exception:
        return None

    if parsed.path != "/v1/audio":
        return None

    raw_path = parse_qs(parsed.query).get("path", [None])[0]
    if not raw_path:
        return None

    requested = Path(unquote(raw_path)).expanduser()
    generated_root, ace_step_root = _resolve_audio_roots()

    by_generated_name = (generated_root / requested.name).resolve()
    if by_generated_name.exists() and by_generated_name.is_file():
        return by_generated_name

    if ace_step_root is not None:
        by_cache_name = (ace_step_root / requested.name).resolve()
        if by_cache_name.exists() and by_cache_name.is_file():
            return by_cache_name

    return None


def _sanitize_stream_url_for_response(stream_url: str | None) -> str | None:
    if not stream_url:
        return None

    if _resolve_stream_file_path(stream_url) is not None:
        return stream_url

    # Only null out local ACE-Step audio URLs that no longer map to mounted files.
    if "/v1/audio?path=" in stream_url:
        return None
    return stream_url


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _as_utc_iso(value: datetime | None) -> str | None:
    if value is None:
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.isoformat()


def _build_request_fingerprint(*, user_id: str, activity_id: str | None, mode: str, mood: str, bpm: int, duration_seconds: int, description: str) -> str:
    payload = {
        "user_id": user_id,
        "activity_id": activity_id or "",
        "mode": mode.strip().lower(),
        "mood": mood.strip().lower(),
        "bpm": int(bpm),
        "duration_seconds": int(duration_seconds),
        "description": " ".join((description or "").strip().lower().split()),
    }
    raw = json.dumps(payload, ensure_ascii=False, sort_keys=True)
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def _resolve_activity_for_music(db: Session, user_id: str, activity_id: str | None) -> str | None:
    if activity_id:
        activity = db.get(Activity, activity_id)
        if not activity or activity.user_id != user_id:
            raise HTTPException(status_code=404, detail="activity not found")
        if activity.ended_at is not None:
            raise HTTPException(status_code=400, detail="activity already ended")
        return activity.id

    active = (
        db.query(Activity)
        .filter(and_(Activity.user_id == user_id, Activity.ended_at.is_(None)))
        .order_by(desc(Activity.started_at))
        .first()
    )
    return active.id if active else None


def _base_request_fingerprint(value: str | None) -> str | None:
    if not value:
        return None
    return value.split(":burst:", 1)[0]


def _related_generated_playlist_items(db: Session, task: MusicTask) -> list[dict]:
    base_fingerprint = _base_request_fingerprint(task.request_fingerprint)
    if not task.activity_id or not base_fingerprint:
        return []

    related_tasks = (
        db.query(MusicTask)
        .filter(
            MusicTask.user_id == task.user_id,
            MusicTask.activity_id == task.activity_id,
            MusicTask.status == "completed",
            MusicTask.stream_url.is_not(None),
            MusicTask.request_fingerprint.is_not(None),
            MusicTask.request_fingerprint.in_(
                [base_fingerprint]
            )
            | MusicTask.request_fingerprint.like(f"{base_fingerprint}:burst:%"),
        )
        .order_by(desc(MusicTask.completed_at), desc(MusicTask.created_at))
        .all()
    )

    items: list[dict] = []
    for related in related_tasks:
        playable_stream_url = _sanitize_stream_url_for_response(related.stream_url)
        if not playable_stream_url:
            continue
        items.append(
            {
                "name": "newly_generated",
                "prompt": related.prompt,
                "stream_url": playable_stream_url,
                "provider": related.provider,
                "status": related.status,
            }
        )
    return items


def get_current_user(
    authorization: str | None = Header(default=None),
    db: Session = Depends(get_db),
) -> User:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(status_code=401, detail="missing bearer token")
    token = authorization.split(" ", 1)[1]
    try:
        user_id = decode_access_token(token)
    except ValueError as exc:
        raise HTTPException(status_code=401, detail=str(exc)) from exc

    user = db.get(User, user_id)
    if not user:
        raise HTTPException(status_code=401, detail="user not found")
    return user


@router.get("/health")
def health():
    return {"ok": True}


@router.get("/music/local-audio")
def music_local_audio(
    path: str | None = Query(default=None, description="Original absolute host path"),
    name: str | None = Query(default=None, description="File name under backend/generated_music"),
):
    generated_root = GENERATED_MUSIC_DIR.resolve()
    allowed_roots = [generated_root]
    ace_step_root: Path | None = None
    try:
        ace_step_root = ACESTEP_AUDIO_CACHE_DIR.resolve()
        allowed_roots.append(ace_step_root)
    except FileNotFoundError:
        # Keep strict behavior if the configured cache root does not exist.
        pass

    def _is_within_allowed_roots(candidate: Path) -> bool:
        candidate_str = str(candidate)
        if "/.cache/acestep/tmp/api_audio/" in candidate_str:
            return True
        for root in allowed_roots:
            root_str = str(root)
            if candidate_str == root_str or candidate_str.startswith(f"{root_str}/"):
                return True
        return False

    target: Path | None = None
    if name:
        safe_name = Path(name).name
        target = (generated_root / safe_name).resolve()
    elif path:
        requested = Path(path).expanduser()
        # Prefer filename mapping to generated_music for host absolute paths.
        target = (generated_root / requested.name).resolve()
        if not target.exists() and ace_step_root is not None:
            ace_step_by_name = (ace_step_root / requested.name).resolve()
            if ace_step_by_name.exists():
                target = ace_step_by_name
        if not target.exists():
            resolved_requested = requested.resolve()
            target = resolved_requested

    if target is None:
        raise HTTPException(status_code=400, detail="provide either name or path")

    if not _is_within_allowed_roots(target):
        raise HTTPException(status_code=403, detail="path outside allowed audio roots")
    if not target.exists() or not target.is_file():
        raise HTTPException(status_code=404, detail="audio file not found")
    return FileResponse(target, media_type="audio/mpeg", filename=target.name)


@router.post("/auth/register", response_model=AuthResponse)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    exists = db.query(User).filter(User.email == payload.email).first()
    if exists:
        raise HTTPException(status_code=409, detail="email already exists")

    user = User(
        id=str(uuid4()),
        email=payload.email,
        password_hash=hash_password(payload.password),
        display_name=payload.display_name,
    )
    db.add(user)
    db.commit()

    token = create_access_token(subject=user.id)
    return AuthResponse(access_token=token, user_id=user.id)


@router.post("/auth/login", response_model=AuthResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == payload.email).first()
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="invalid credentials")

    if needs_rehash(user.password_hash):
        user.password_hash = hash_password(payload.password)
        db.commit()

    token = create_access_token(subject=user.id)
    return AuthResponse(access_token=token, user_id=user.id)


@router.post("/activities/start")
def start_activity(
    payload: ActivityStartRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if payload.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="cannot write another user's activity")

    activity = Activity(
        id=str(uuid4()),
        user_id=current_user.id,
        activity_type=payload.activity_type,
        started_at=_utc_now(),
        latitude=payload.latitude,
        longitude=payload.longitude,
    )
    db.add(activity)
    db.commit()

    return {
        "activity_id": activity.id,
        "user_id": current_user.id,
        "activity_type": activity.activity_type,
        "status": "started",
    }


@router.post("/activities/stop")
def stop_activity(
    payload: ActivityStopRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    activity = db.get(Activity, payload.activity_id)
    if not activity or activity.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="activity not found")

    activity.duration_seconds = payload.duration_seconds
    activity.distance_km = payload.distance_km or 0
    activity.ended_at = _utc_now()
    activity.summary = "Consistent effort detected. Keep focus and recovery balanced."

    active_tasks = (
        db.query(MusicTask)
        .filter(
            MusicTask.user_id == current_user.id,
            MusicTask.activity_id == activity.id,
            MusicTask.status.in_(["queued", "processing"]),
        )
        .all()
    )
    cancelled_task_ids: list[str] = []
    for task in active_tasks:
        task.is_cancel_requested = True
        task.status = "cancelled"
        task.error_message = "Cancelled because activity ended"
        task.completed_at = _utc_now()
        cancelled_task_ids.append(task.id)

    db.commit()

    return {
        "activity_id": activity.id,
        "duration_seconds": activity.duration_seconds,
        "distance_km": activity.distance_km,
        "summary": activity.summary,
        "cancelled_music_tasks": cancelled_task_ids,
    }


@router.get("/activities/history")
def activities_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
    activity_type: str | None = None,
):
    query = db.query(Activity).filter(Activity.user_id == current_user.id)
    if activity_type:
        query = query.filter(Activity.activity_type == activity_type)

    total = query.count()
    items = (
        query.order_by(desc(Activity.started_at))
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )
    return {
        "items": [
            {
                "id": item.id,
                "activity_type": item.activity_type,
                "started_at": _as_utc_iso(item.started_at),
                "ended_at": _as_utc_iso(item.ended_at),
                "duration_seconds": item.duration_seconds,
                "distance_km": item.distance_km,
                "summary": item.summary,
            }
            for item in items
        ],
        "page": page,
        "page_size": page_size,
        "total": total,
    }


@router.post("/music/generate", response_model=MusicGenerateResponse)
def generate_music(
    payload: MusicGenerateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if payload.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="cannot request for another user")

    description = (payload.description or "").strip()
    structured_context = (
        f"mode={payload.mode}, mood={payload.mood}, instrumental={payload.instrumental}, "
        f"bpm={payload.bpm}, duration={payload.duration_seconds}s"
    )
    prompt = (
        f"user_request={description}; {structured_context}"
        if description
        else structured_context
    )
    provider = get_music_provider()

    resolved_activity_id = _resolve_activity_for_music(db, current_user.id, payload.activity_id)
    request_fingerprint = _build_request_fingerprint(
        user_id=current_user.id,
        activity_id=resolved_activity_id,
        mode=payload.mode,
        mood=payload.mood,
        bpm=payload.bpm,
        duration_seconds=payload.duration_seconds,
        description=description,
    )

    existing_task = (
        db.query(MusicTask)
        .filter(
            MusicTask.user_id == current_user.id,
            MusicTask.request_fingerprint == request_fingerprint,
            MusicTask.status.in_(["queued", "processing"]),
        )
        .order_by(desc(MusicTask.created_at))
        .first()
    )

    metadata = payload.model_dump(exclude={"user_id"})
    pool_entries = find_best_entries(
        db,
        scenario=payload.mode,
        mood=payload.mood,
        bpm=payload.bpm,
        duration=payload.duration_seconds,
        free_text=description,
        limit=PLAYLIST_TARGET_SIZE,
    )
    pool_models = [
        MusicPoolEntrySchema(
            name=entry.name,
            prompt=entry.prompt,
            scenario=entry.scenario,
            mood=entry.mood,
            bpm=entry.bpm,
            duration_seconds=entry.duration_seconds,
            stream_url=entry.stream_url,
            tags=entry.tags,
            score=entry.score,
        )
        for entry in pool_entries
    ]
    pool_data = pool_models[0] if pool_models else None
    refill_deficit = max(0, PLAYLIST_TARGET_SIZE - len(pool_models))
    burst_cap = BURST_REFILL_MAX_TASKS
    if provider.name == "acestep":
        burst_cap = max(1, min(BURST_REFILL_MAX_TASKS, ACESTEP_BURST_REFILL_MAX_TASKS))
    burst_refill_count = min(refill_deficit, burst_cap)

    if refill_deficit == 0:
        should_rotate_generation = bool(
            POOL_FORCE_GENERATION_WHEN_FULL
            and resolved_activity_id
            and provider.name != "pool"
        )
        if should_rotate_generation:
            need_generation = True
            burst_refill_count = 1
            task_status = "queued"
            task_provider = provider.name
            logger.info(
                "music_refill_rotation_enqueued_pool_target_met user_id=%s activity_id=%s matched_pool=%s target=%s provider=%s",
                current_user.id,
                resolved_activity_id,
                len(pool_models),
                PLAYLIST_TARGET_SIZE,
                provider.name,
            )
        else:
            need_generation = False
            task_status = "completed"
            task_provider = "pool"
            logger.info(
                "music_refill_skipped_pool_target_met user_id=%s activity_id=%s matched_pool=%s target=%s provider=%s",
                current_user.id,
                resolved_activity_id,
                len(pool_models),
                PLAYLIST_TARGET_SIZE,
                provider.name,
            )
    else:
        need_generation = burst_refill_count > 0
        task_status = "queued" if need_generation else "completed"
        task_provider = provider.name if need_generation else "pool"

    if existing_task:
        return MusicGenerateResponse(
            task_id=existing_task.id,
            prompt=existing_task.prompt,
            provider=existing_task.provider,
            status=existing_task.status,
            reused_task=True,
            activity_id=existing_task.activity_id,
            from_pool=bool(pool_models),
            pool_entry=pool_data,
            pool_entries=pool_models,
        )

    task_id = str(uuid4())
    primary_task = MusicTask(
        id=task_id,
        user_id=current_user.id,
        prompt=prompt,
        provider=task_provider,
        status=task_status,
        stream_url=None if need_generation else (pool_data.stream_url if pool_data else None),
        request_fingerprint=request_fingerprint,
        activity_id=resolved_activity_id,
        completed_at=None if need_generation else _utc_now(),
        pool_entries_snapshot=json.dumps([item.model_dump() for item in pool_models], ensure_ascii=False),
    )

    tasks_to_create = [primary_task]
    if need_generation and burst_refill_count > 1:
        for burst_index in range(1, burst_refill_count):
            tasks_to_create.append(
                MusicTask(
                    id=str(uuid4()),
                    user_id=current_user.id,
                    prompt=prompt,
                    provider=provider.name,
                    status="queued",
                    stream_url=None,
                    request_fingerprint=f"{request_fingerprint}:burst:{burst_index}",
                    activity_id=resolved_activity_id,
                    completed_at=None,
                    pool_entries_snapshot=json.dumps([item.model_dump() for item in pool_models], ensure_ascii=False),
                )
            )

    db.add_all(tasks_to_create)
    db.commit()

    if need_generation:
        base_metadata = {
            **metadata,
            "activity_id": resolved_activity_id,
            "request_fingerprint": request_fingerprint,
            "description": description,
            "burst_refill_total": burst_refill_count,
        }
        for burst_index, task_model in enumerate(tasks_to_create):
            payload_metadata = {
                **base_metadata,
                "burst_refill_index": burst_index,
            }
            if burst_index > 0:
                payload_metadata["request_fingerprint"] = f"{request_fingerprint}:burst:{burst_index}"
            generate_music_task.delay(task_model.id, task_model.prompt, payload_metadata)

    return MusicGenerateResponse(
        task_id=task_id,
        prompt=prompt,
        provider=task_provider,
        status=task_status,
        reused_task=False,
        activity_id=resolved_activity_id,
        from_pool=bool(pool_models),
        pool_entry=pool_data,
        pool_entries=pool_models,
    )


@router.get("/music/pool/entries")
def browse_music_pool(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    scenario: str | None = None,
    mood: str | None = None,
    limit: int = Query(default=80, ge=1, le=200),
):
    _ = current_user
    entries = list_pool_entries_for_browse(
        db,
        scenario=scenario,
        mood=mood,
        limit=limit,
    )
    return {
        "items": [
            {
                "id": f"pool-{entry.id}",
                "name": entry.name,
                "prompt": entry.prompt,
                "scenario": entry.scenario,
                "mood": entry.mood,
                "stream_url": entry.stream_url,
                "provider": "pool",
                "status": "completed",
                "created_at": entry.created_at,
            }
            for entry in entries
        ]
    }


@router.get("/music/history")
def music_tasks_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
    status: str | None = None,
):
    query = db.query(MusicTask).filter(MusicTask.user_id == current_user.id)
    if status:
        query = query.filter(MusicTask.status == status)

    total = query.count()
    items = (
        query.order_by(desc(MusicTask.created_at))
        .offset((page - 1) * page_size)
        .limit(page_size)
        .all()
    )

    return {
        "items": [
            {
                "id": item.id,
                "status": item.status,
                "prompt": item.prompt,
                "provider": item.provider,
                "stream_url": _sanitize_stream_url_for_response(item.stream_url),
                "activity_id": item.activity_id,
                "is_cancel_requested": item.is_cancel_requested,
                "created_at": _as_utc_iso(item.created_at),
                "completed_at": _as_utc_iso(item.completed_at),
            }
            for item in items
        ],
        "page": page,
        "page_size": page_size,
        "total": total,
    }


@router.get("/music/tasks/{task_id}")
def music_task_status(
    task_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    task = db.get(MusicTask, task_id)
    if not task or task.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="task not found")

    pool_entries: list[dict] = []
    if task.pool_entries_snapshot:
        try:
            parsed = json.loads(task.pool_entries_snapshot)
            if isinstance(parsed, list):
                pool_entries = [entry for entry in parsed if isinstance(entry, dict)]
        except json.JSONDecodeError:
            pool_entries = []

    playlist_entries = _related_generated_playlist_items(db, task)

    task_stream_url = _sanitize_stream_url_for_response(task.stream_url)

    if not playlist_entries and task_stream_url:
        playlist_entries = [
            {
                "name": "newly_generated",
                "prompt": task.prompt,
                "stream_url": task_stream_url,
                "provider": task.provider,
                "status": task.status,
            }
        ]

    generated_urls = {
        item.get("stream_url")
        for item in playlist_entries
        if isinstance(item.get("stream_url"), str) and item.get("stream_url")
    }
    playlist_entries.extend(
        [
            item
            for item in pool_entries
            if isinstance(item.get("stream_url"), str)
            and item.get("stream_url")
            and item.get("stream_url") not in generated_urls
        ]
    )

    return {
        "task_id": task.id,
        "status": task.status,
        "provider": task.provider,
        "stream_url": task_stream_url,
        "error_message": task.error_message,
        "prompt": task.prompt,
        "activity_id": task.activity_id,
        "is_cancel_requested": task.is_cancel_requested,
        "playlist_entries": playlist_entries,
    }
