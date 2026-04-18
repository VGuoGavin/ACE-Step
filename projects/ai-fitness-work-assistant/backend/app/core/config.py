import os

from pydantic import BaseModel


def _parse_bool(value: str | None, default: bool) -> bool:
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


_DEFAULT_ACESTEP_PROMPT_TEMPLATE = (
    "A {mood} {mode} session mix at {bpm} BPM for {duration_seconds}s, "
    "instrumental={instrumental}."
)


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

    # ACE-Step provider configuration
    acestep_api_url: str = os.getenv("ACESTEP_API_URL", "http://localhost:8001")
    acestep_api_key: str | None = os.getenv("ACESTEP_API_KEY")
    acestep_model: str = os.getenv("ACESTEP_MODEL", "acestep-v15-turbo")
    acestep_audio_format: str = os.getenv("ACESTEP_AUDIO_FORMAT", "mp3")
    acestep_thinking_mode: bool = _parse_bool(os.getenv("ACESTEP_THINKING_MODE"), True)
    acestep_prompt_template: str = os.getenv("ACESTEP_PROMPT_TEMPLATE", _DEFAULT_ACESTEP_PROMPT_TEMPLATE)
    acestep_poll_interval: float = float(os.getenv("ACESTEP_POLL_INTERVAL", "5.0"))
    acestep_poll_attempts: int = int(os.getenv("ACESTEP_POLL_ATTEMPTS", "120"))
    acestep_http_timeout: float = float(os.getenv("ACESTEP_HTTP_TIMEOUT", "300"))
    acestep_http_retry_attempts: int = int(os.getenv("ACESTEP_HTTP_RETRY_ATTEMPTS", "3"))
    acestep_http_retry_backoff_seconds: float = float(
        os.getenv("ACESTEP_HTTP_RETRY_BACKOFF_SECONDS", "2.0")
    )
    acestep_batch_size: int = int(os.getenv("ACESTEP_BATCH_SIZE", "1"))
    acestep_stream_host_override: str | None = os.getenv("ACESTEP_STREAM_HOST_OVERRIDE")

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
