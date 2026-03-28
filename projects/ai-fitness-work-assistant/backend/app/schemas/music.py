from pydantic import BaseModel


class MusicPoolEntrySchema(BaseModel):
    name: str | None = None
    prompt: str
    stream_url: str
    scenario: str | None = None
    mood: str | None = None
    bpm: int | None = None
    duration_seconds: int | None = None
    tags: str | None = None
    score: float
    bpm: int | None = None
    duration_seconds: int | None = None
    tags: str | None = None
    score: float


class MusicGenerateResponse(BaseModel):
    task_id: str
    prompt: str
    provider: str
    status: str
    from_pool: bool = False
    pool_entry: MusicPoolEntrySchema | None = None
