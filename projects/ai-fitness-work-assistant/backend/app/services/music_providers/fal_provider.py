from app.core.config import settings
from app.services.music_providers.base import MusicGenerationResult, MusicProvider


class FalMusicProvider(MusicProvider):
    name = "fal"

    def generate(
        self,
        task_id: str,
        prompt: str,
        metadata: dict | None = None,
    ) -> MusicGenerationResult:
        if not settings.fal_api_key:
            return MusicGenerationResult(
                status="failed",
                error_message="FAL_API_KEY is not configured",
            )
        # Placeholder: integrate fal.ai async submit + poll here.
        return MusicGenerationResult(
            status="completed",
            stream_url=f"https://fal.example/{task_id}.mp3",
        )
