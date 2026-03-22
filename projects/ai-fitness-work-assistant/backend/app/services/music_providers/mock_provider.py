from app.services.music_providers.base import MusicGenerationResult, MusicProvider


class MockMusicProvider(MusicProvider):
    name = "mock"

    def generate(
        self,
        task_id: str,
        prompt: str,
        metadata: dict | None = None,
    ) -> MusicGenerationResult:
        return MusicGenerationResult(
            status="completed",
            stream_url=f"https://example.com/generated/{task_id}.mp3",
        )
