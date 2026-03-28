from pathlib import Path
from urllib.parse import quote

from app.core.config import settings
from app.core.db import SessionLocal
from app.services.music_pool import store_entry

AUDIO_DIR = Path.home() / ".openclaw/workspace/ace-step/.cache/acestep/tmp/api_audio"


def build_stream_url(path: Path) -> str:
    encoded = quote(path.as_posix(), safe="")
    base = settings.acestep_api_url.rstrip("/")
    return f"{base}/v1/audio?path={encoded}"


def main(limit: int | None = None):
    files = sorted([p for p in AUDIO_DIR.glob("*.mp3")])
    if limit:
        files = files[:limit]
    with SessionLocal() as session:
        for idx, path in enumerate(files, start=1):
            name = path.stem.replace('-', ' ').replace('_', ' ').title()
            stream_url = build_stream_url(path)
            print(f"Importing {name} -> {stream_url}")
            store_entry(
                session,
                prompt=name,
                name=name,
                stream_url=stream_url,
                scenario=None,
                mood=None,
                bpm=None,
                duration=None,
            )
        session.commit()


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Import ACE-Step cache into the music pool")
    parser.add_argument("--limit", type=int, default=None)
    args = parser.parse_args()
    main(limit=args.limit)
