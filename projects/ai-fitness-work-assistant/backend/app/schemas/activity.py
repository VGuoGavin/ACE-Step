from pydantic import BaseModel, Field
from typing import Literal, Optional


ActivityType = Literal["running", "reading", "working"]


class ActivityStartRequest(BaseModel):
    user_id: str
    activity_type: ActivityType


class ActivityStopRequest(BaseModel):
    activity_id: str
    duration_seconds: int = Field(ge=0)
    distance_km: Optional[float] = Field(default=0, ge=0)


class MusicGenerateRequest(BaseModel):
    user_id: str
    mode: ActivityType
    mood: str = "focused"
    instrumental: bool = True
    bpm: int = Field(default=120, ge=60, le=220)
    duration_seconds: int = Field(default=120, ge=30, le=600)
