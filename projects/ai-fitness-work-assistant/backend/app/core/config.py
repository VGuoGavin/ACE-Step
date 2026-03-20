import os

from pydantic import BaseModel


class Settings(BaseModel):
    app_name: str = "AI Fitness Work Assistant API"
    environment: str = os.getenv("ENVIRONMENT", "dev")
    database_url: str = os.getenv(
        "DATABASE_URL", "postgresql+psycopg://postgres:postgres@localhost:5432/afwa"
    )
    redis_url: str = os.getenv("REDIS_URL", "redis://localhost:6379/0")
    jwt_secret: str = os.getenv("JWT_SECRET", "change-me")

    # Password hashing policy
    password_scheme: str = os.getenv("PASSWORD_SCHEME", "argon2")

    # Music provider config
    music_provider: str = os.getenv("MUSIC_PROVIDER", "mock")
    fal_api_key: str | None = os.getenv("FAL_API_KEY")
    fal_model: str = os.getenv("FAL_MODEL", "fal-ai/musicgen")
    replicate_api_token: str | None = os.getenv("REPLICATE_API_TOKEN")
    replicate_model: str = os.getenv("REPLICATE_MODEL", "meta/musicgen")

    # Optional PostGIS mode for migrations
    enable_postgis: bool = os.getenv("ENABLE_POSTGIS", "false").lower() == "true"

    # CORS
    cors_allow_origins_raw: str = os.getenv("CORS_ALLOW_ORIGINS", "*")

    @property
    def cors_allow_origins(self) -> list[str]:
        raw = self.cors_allow_origins_raw.strip()
        if not raw:
            return ["*"]
        if raw == "*":
            return ["*"]
        return [origin.strip() for origin in raw.split(",") if origin.strip()]


settings = Settings()
