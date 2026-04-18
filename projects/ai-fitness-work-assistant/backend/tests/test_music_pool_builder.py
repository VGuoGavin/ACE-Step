from pathlib import Path

from scripts.music_pool_builder import (
    cleanup_artifacts,
    extract_json_object,
    parse_json_response,
)


def test_extract_json_object_from_fenced_block():
    text = '```json\n{"a": 1, "b": "x"}\n```'
    assert extract_json_object(text) == '{"a": 1, "b": "x"}'


def test_parse_json_response_accepts_prefixed_text():
    text = 'Here is the result:\n{"mode":"run","mood":"energetic"}'
    parsed = parse_json_response(text)
    assert parsed["mode"] == "run"
    assert parsed["mood"] == "energetic"


def test_cleanup_artifacts_removes_mp3_and_clears_report(tmp_path: Path):
    generated = tmp_path / "generated_music"
    generated.mkdir()
    (generated / "one.mp3").write_bytes(b"a")
    (generated / "two.mp3").write_bytes(b"b")

    report = tmp_path / "evaluation_reports.jsonl"
    report.write_text('{"x":1}\n{"x":2}\n', encoding="utf-8")

    removed = cleanup_artifacts(generated_dir=generated, report_path=report)

    assert removed == 2
    assert list(generated.glob("*.mp3")) == []
    assert report.read_text(encoding="utf-8") == ""
