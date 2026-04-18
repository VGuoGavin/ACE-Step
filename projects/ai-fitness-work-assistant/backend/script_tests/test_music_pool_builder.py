import json
from pathlib import Path

import numpy as np

from scripts.music_pool_builder import (
    append_jsonl,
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


def test_append_jsonl_serializes_numpy_values(tmp_path: Path):
    report = tmp_path / "evaluation_reports.jsonl"

    append_jsonl(
        report,
        {
            "tempo": np.array([126.5]),
            "score": np.float32(0.42),
            "flags": {"speech": np.float64(0.7)},
        },
    )

    lines = report.read_text(encoding="utf-8").strip().splitlines()
    assert len(lines) == 1
    payload = json.loads(lines[0])
    assert payload["tempo"] == [126.5]
    assert abs(payload["score"] - 0.42) < 1e-6
    assert abs(payload["flags"]["speech"] - 0.7) < 1e-9
