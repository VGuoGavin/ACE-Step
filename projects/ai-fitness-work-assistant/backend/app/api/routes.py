from fastapi import APIRouter
from app.schemas.activity import ActivityStartRequest, ActivityStopRequest, MusicGenerateRequest
from uuid import uuid4

router = APIRouter()


@router.get("/health")
def health():
    return {"ok": True}


@router.post("/activities/start")
def start_activity(payload: ActivityStartRequest):
    return {
        "activity_id": str(uuid4()),
        "user_id": payload.user_id,
        "activity_type": payload.activity_type,
        "status": "started",
    }


@router.post("/activities/stop")
def stop_activity(payload: ActivityStopRequest):
    return {
        "activity_id": payload.activity_id,
        "duration_seconds": payload.duration_seconds,
        "distance_km": payload.distance_km,
        "summary": "MVP summary: good consistency. Keep a steady pace next session.",
    }


@router.post("/music/generate")
def generate_music(payload: MusicGenerateRequest):
    # Stub: replace with Celery async task + fal.ai/Replicate/ACE-Step connector
    prompt = (
        f"mode={payload.mode}, mood={payload.mood}, instrumental={payload.instrumental}, "
        f"bpm={payload.bpm}, duration={payload.duration_seconds}s"
    )
    return {
        "task_id": str(uuid4()),
        "prompt": prompt,
        "status": "queued",
        "stream_url": "https://example.com/fake-music-stream.mp3",
    }
