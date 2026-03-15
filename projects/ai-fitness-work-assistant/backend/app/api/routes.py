from datetime import datetime
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Header
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.security import (
    hash_password,
    verify_password,
    create_access_token,
    decode_access_token,
)
from app.models.user import User
from app.models.activity import Activity
from app.models.music_task import MusicTask
from app.schemas.auth import RegisterRequest, LoginRequest, AuthResponse
from app.schemas.activity import ActivityStartRequest, ActivityStopRequest, MusicGenerateRequest
from app.services.music import generate_music_task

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
    activity.summary = "MVP summary: consistent effort. Keep focus and recovery balanced."
    db.commit()

    return {
        "activity_id": activity.id,
        "duration_seconds": activity.duration_seconds,
        "distance_km": activity.distance_km,
        "summary": activity.summary,
    }


@router.post("/music/generate")
def generate_music(
    payload: MusicGenerateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if payload.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="cannot request for another user")

    prompt = (
        f"mode={payload.mode}, mood={payload.mood}, instrumental={payload.instrumental}, "
        f"bpm={payload.bpm}, duration={payload.duration_seconds}s"
    )
    task_id = str(uuid4())
    task = MusicTask(id=task_id, user_id=current_user.id, prompt=prompt, status="queued")
    db.add(task)
    db.commit()

    generate_music_task.delay(task_id, prompt)

    return {
        "task_id": task_id,
        "prompt": prompt,
        "status": "queued",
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
        "stream_url": task.stream_url,
        "prompt": task.prompt,
    }
