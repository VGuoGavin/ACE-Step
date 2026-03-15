from pydantic import BaseModel
import os


class Settings(BaseModel):
    app_name: str = "AI Fitness Work Assistant API"
    environment: str = os.getenv("ENVIRONMENT", "dev")
    database_url: str = os.getenv(
        "DATABASE_URL", "postgresql+psycopg://postgres:postgres@localhost:5432/afwa"
    )
    redis_url: str = os.getenv("REDIS_URL", "redis://localhost:6379/0")
    jwt_secret: str = os.getenv("JWT_SECRET", "change-me")
    music_provider: str = os.getenv("MUSIC_PROVIDER", "replicate")


settings = Settings()
