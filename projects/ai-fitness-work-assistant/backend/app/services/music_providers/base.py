from dataclasses import dataclass
from typing import Any, Mapping


@dataclass
class MusicGenerationResult:
    status: str
    stream_url: str | None = None
    error_message: str | None = None


class MusicProvider:
    name: str = "base"

    def generate(
        self,
        task_id: str,
        prompt: str,
        metadata: Mapping[str, Any] | None = None,
    ) -> MusicGenerationResult:
        raise NotImplementedError
