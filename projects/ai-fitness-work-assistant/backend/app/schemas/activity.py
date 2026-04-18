from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

ActivityType = Literal["running", "reading", "working"]


class ActivityStartRequest(BaseModel):
    user_id: str
    activity_type: ActivityType
    latitude: float | None = None
    longitude: float | None = None


class ActivityStopRequest(BaseModel):
    activity_id: str
    duration_seconds: int = Field(ge=0)
    distance_km: float | None = Field(default=0, ge=0)


class MusicGenerateRequest(BaseModel):
    user_id: str
    activity_id: str | None = None
    mode: ActivityType
    mood: str = "focused"
    instrumental: bool = True
    bpm: int = Field(default=120, ge=60, le=220)
    duration_seconds: int = Field(default=120, ge=30, le=600)
    description: str | None = None


class ActivityHistoryItem(BaseModel):
    id: str
    activity_type: str
    started_at: datetime
    ended_at: datetime | None
    duration_seconds: int
    distance_km: float
    summary: str | None


class MusicTaskHistoryItem(BaseModel):
    id: str
    status: str
    prompt: str
    provider: str
    stream_url: str | None
    created_at: datetime
    completed_at: datetime | None


class PaginatedResponse(BaseModel):
    items: list
    page: int
    page_size: int
    total: int
