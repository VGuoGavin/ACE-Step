from pathlib import Path
from urllib.parse import quote

from app.api import routes


def _write_dummy_mp3(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"ID3\x04\x00\x00\x00\x00\x00\x23dummy")


def test_music_local_audio_name_from_generated_dir(client, monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace_step_cache" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    track = generated_dir / "sample.mp3"
    _write_dummy_mp3(track)

    resp = client.get("/music/local-audio", params={"name": track.name})
    assert resp.status_code == 200
    assert resp.headers["content-type"].startswith("audio/mpeg")


def test_music_local_audio_path_from_acestep_cache(client, monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace-step" / ".cache" / "acestep" / "tmp" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    track = ace_step_dir / "ace-track.mp3"
    _write_dummy_mp3(track)

    resp = client.get("/music/local-audio", params={"path": str(track)})
    assert resp.status_code == 200
    assert resp.headers["content-type"].startswith("audio/mpeg")


def test_music_local_audio_maps_host_absolute_path_to_acestep_cache(client, monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace-step" / ".cache" / "acestep" / "tmp" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    track = ace_step_dir / "ace-track-2.mp3"
    _write_dummy_mp3(track)

    host_like_path = (
        "/Users/rookie/.openclaw/workspace/ace-step/.cache/acestep/tmp/api_audio/"
        f"{track.name}"
    )
    resp = client.get("/music/local-audio", params={"path": host_like_path})
    assert resp.status_code == 200
    assert resp.headers["content-type"].startswith("audio/mpeg")


def test_music_local_audio_rejects_outside_allowed_roots(client, monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace-step" / ".cache" / "acestep" / "tmp" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    outside_file = tmp_path / "outside" / "blocked.mp3"
    _write_dummy_mp3(outside_file)

    resp = client.get("/music/local-audio", params={"path": str(outside_file)})
    assert resp.status_code == 403
    assert resp.json()["detail"] == "path outside allowed audio roots"


def test_sanitize_stream_url_for_response_hides_missing_local_audio(monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace-step" / ".cache" / "acestep" / "tmp" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    missing_host_path = (
        "/Users/rookie/.openclaw/workspace/project/projects/ai-fitness-work-assistant/"
        "backend/generated_music/missing-track.mp3"
    )
    stream_url = f"http://127.0.0.1:8001/v1/audio?path={quote(missing_host_path)}"

    assert routes._sanitize_stream_url_for_response(stream_url) is None


def test_sanitize_stream_url_for_response_keeps_existing_local_audio(monkeypatch, tmp_path):
    generated_dir = tmp_path / "generated_music"
    ace_step_dir = tmp_path / "ace-step" / ".cache" / "acestep" / "tmp" / "api_audio"
    monkeypatch.setattr(routes, "GENERATED_MUSIC_DIR", generated_dir)
    monkeypatch.setattr(routes, "ACESTEP_AUDIO_CACHE_DIR", ace_step_dir)

    track = ace_step_dir / "ok-track.mp3"
    _write_dummy_mp3(track)
    host_like_path = (
        "/Users/rookie/.openclaw/workspace/ace-step/.cache/acestep/tmp/api_audio/"
        f"{track.name}"
    )
    stream_url = f"http://127.0.0.1:8001/v1/audio?path={quote(host_like_path)}"

    assert routes._sanitize_stream_url_for_response(stream_url) == stream_url
