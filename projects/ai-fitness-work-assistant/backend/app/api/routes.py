from datetime import datetime
from uuid import uuid4

from fastapi import APIRouter, Depends, Header, HTTPException, Query
from sqlalchemy import desc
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
        started_at=datetime.utcnow(),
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
    activity.ended_at = datetime.utcnow()
    activity.summary = "Consistent effort detected. Keep focus and recovery balanced."
    db.commit()

    return {
        "activity_id": activity.id,
        "duration_seconds": activity.duration_seconds,
        "distance_km": activity.distance_km,
        "summary": activity.summary,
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
                "started_at": item.started_at,
                "ended_at": item.ended_at,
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
    prompt = description if description else (
        f"mode={payload.mode}, mood={payload.mood}, instrumental={payload.instrumental}, "
        f"bpm={payload.bpm}, duration={payload.duration_seconds}s"
    )
    provider = get_music_provider()
    task_id = str(uuid4())
    task = MusicTask(
        id=task_id,
        user_id=current_user.id,
        prompt=prompt,
        provider=provider.name,
        status="queued",
    )
    db.add(task)
    db.commit()

    metadata = payload.dict(exclude={"user_id"})
    pool_entries = find_best_entries(
        db,
        scenario=payload.mode,
        mood=payload.mood,
        bpm=payload.bpm,
        duration=payload.duration_seconds,
        limit=8,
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

    generate_music_task.delay(task_id, prompt, metadata)

    return MusicGenerateResponse(
        task_id=task_id,
        prompt=prompt,
        provider=provider.name,
        status="queued",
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
                "stream_url": item.stream_url,
                "created_at": item.created_at,
                "completed_at": item.completed_at,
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

    return {
        "task_id": task.id,
        "status": task.status,
        "provider": task.provider,
        "stream_url": task.stream_url,
        "error_message": task.error_message,
        "prompt": task.prompt,
    }
