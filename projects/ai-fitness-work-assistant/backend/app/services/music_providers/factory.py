from app.core.config import settings
from app.services.music_providers.acestep_provider import AceStepMusicProvider
from app.services.music_providers.base import MusicProvider
from app.services.music_providers.fal_provider import FalMusicProvider
from app.services.music_providers.mock_provider import MockMusicProvider
from app.services.music_providers.replicate_provider import ReplicateMusicProvider


def get_music_provider() -> MusicProvider:
    provider = settings.music_provider.lower().strip()
    if provider == "acestep":
        return AceStepMusicProvider()
    if provider == "fal":
        return FalMusicProvider()
    if provider == "replicate":
        return ReplicateMusicProvider()
    return MockMusicProvider()
