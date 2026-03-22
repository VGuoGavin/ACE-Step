from app.core.config import settings
from app.services.music_providers.base import MusicGenerationResult, MusicProvider


class ReplicateMusicProvider(MusicProvider):
    name = "replicate"

    def generate(
        self,
        task_id: str,
        prompt: str,
        metadata: dict | None = None,
    ) -> MusicGenerationResult:
        if not settings.replicate_api_token:
            return MusicGenerationResult(
                status="failed",
                error_message="REPLICATE_API_TOKEN is not configured",
            )
        # Placeholder: integrate replicate prediction create/poll APIs.
        return MusicGenerationResult(
            status="completed",
            stream_url=f"https://replicate.example/{task_id}.mp3",
        )
