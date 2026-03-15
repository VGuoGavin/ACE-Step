from dataclasses import dataclass


@dataclass
class MusicGenerationResult:
    status: str
    stream_url: str | None = None
    error_message: str | None = None


class MusicProvider:
    name: str = "base"

    def generate(self, task_id: str, prompt: str) -> MusicGenerationResult:
        raise NotImplementedError
