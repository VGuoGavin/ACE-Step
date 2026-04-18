from types import SimpleNamespace

from app.api import routes


def _register_and_start(client):
    auth = client.post(
        "/auth/register",
        json={"email": "lifecycle@example.com", "password": "***"},
    ).json()
    headers = {"Authorization": f"Bearer {auth['access_token']}"}
    user_id = auth["user_id"]
    activity = client.post(
        "/activities/start",
        headers=headers,
        json={"user_id": user_id, "activity_type": "running"},
    ).json()
    return headers, user_id, activity["activity_id"]


def _fake_pool_entry(idx: int):
    return SimpleNamespace(
        name=f"track-{idx}",
        prompt=f"prompt-{idx}",
        scenario="running",
        mood="focused",
        bpm=120,
        duration_seconds=60,
        stream_url=f"https://example.com/{idx}.mp3",
        tags="running,focused",
        score=10.0,
    )


def test_generate_music_reuses_inflight_task_and_stop_cancels(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    # Keep task in queued state so idempotency and cancellation can be verified.
    monkeypatch.setattr(routes.generate_music_task, "delay", lambda *args, **kwargs: None)

    payload = {
        "user_id": user_id,
        "activity_id": activity_id,
        "mode": "running",
        "mood": "energetic",
        "bpm": 150,
        "duration_seconds": 60,
        "description": "跑步冲刺训练，鼓点强",
    }

    first = client.post("/music/generate", headers=headers, json=payload)
    assert first.status_code == 200
    first_body = first.json()
    assert first_body["reused_task"] is False
    assert first_body["activity_id"] == activity_id

    second = client.post("/music/generate", headers=headers, json=payload)
    assert second.status_code == 200
    second_body = second.json()
    assert second_body["reused_task"] is True
    assert second_body["task_id"] == first_body["task_id"]

    stop = client.post(
        "/activities/stop",
        headers=headers,
        json={"activity_id": activity_id, "duration_seconds": 120, "distance_km": 1.2},
    )
    assert stop.status_code == 200
    cancelled_ids = stop.json()["cancelled_music_tasks"]
    assert first_body["task_id"] in cancelled_ids

    status = client.get(f"/music/tasks/{first_body['task_id']}", headers=headers)
    assert status.status_code == 200
    assert status.json()["status"] == "cancelled"
    assert status.json()["is_cancel_requested"] is True


def test_music_task_status_includes_playlist_snapshot(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes.generate_music_task, "delay", lambda *args, **kwargs: None)

    resp = client.post(
        "/music/generate",
        headers=headers,
        json={
            "user_id": user_id,
            "activity_id": activity_id,
            "mode": "running",
            "mood": "focused",
            "bpm": 130,
            "duration_seconds": 60,
            "description": "steady running groove",
        },
    )
    assert resp.status_code == 200
    task_id = resp.json()["task_id"]

    status = client.get(f"/music/tasks/{task_id}", headers=headers)
    assert status.status_code == 200
    body = status.json()
    assert body["status"] == "queued"
    assert body["activity_id"] == activity_id
    assert "playlist_entries" in body
    assert isinstance(body["playlist_entries"], list)


def test_skip_generation_when_playlist_already_has_20(client, monkeypatch, caplog):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes, "POOL_FORCE_GENERATION_WHEN_FULL", False)
    monkeypatch.setattr(routes, "find_best_entries", lambda *args, **kwargs: [_fake_pool_entry(i) for i in range(20)])

    called = {"count": 0}

    def _delay(*args, **kwargs):
        called["count"] += 1

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    with caplog.at_level("INFO", logger="app.api.routes"):
        resp = client.post(
            "/music/generate",
            headers=headers,
            json={
                "user_id": user_id,
                "activity_id": activity_id,
                "mode": "running",
                "mood": "focused",
                "bpm": 120,
                "duration_seconds": 60,
                "description": "playlist already full",
            },
        )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "completed"
    assert body["provider"] == "pool"
    assert len(body["pool_entries"]) == 20
    assert called["count"] == 0
    assert "music_refill_skipped_pool_target_met" in caplog.text


def test_pool_target_full_can_enqueue_rotation_generation(client, monkeypatch, caplog):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes, "POOL_FORCE_GENERATION_WHEN_FULL", True)
    monkeypatch.setattr(routes, "find_best_entries", lambda *args, **kwargs: [_fake_pool_entry(i) for i in range(20)])

    called = {"count": 0}

    def _delay(*args, **kwargs):
        called["count"] += 1

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    with caplog.at_level("INFO", logger="app.api.routes"):
        resp = client.post(
            "/music/generate",
            headers=headers,
            json={
                "user_id": user_id,
                "activity_id": activity_id,
                "mode": "running",
                "mood": "focused",
                "bpm": 120,
                "duration_seconds": 60,
                "description": "rotation while pool full",
            },
        )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "queued"
    assert body["provider"] != "pool"
    assert len(body["pool_entries"]) == 20
    assert called["count"] == 1
    assert "music_refill_rotation_enqueued_pool_target_met" in caplog.text


def test_dispatch_generation_uses_burst_refill_count(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes, "find_best_entries", lambda *args, **kwargs: [_fake_pool_entry(i) for i in range(5)])

    called_task_ids: list[str] = []

    def _delay(task_id, *args, **kwargs):
        called_task_ids.append(task_id)

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    resp = client.post(
        "/music/generate",
        headers=headers,
        json={
            "user_id": user_id,
            "activity_id": activity_id,
            "mode": "running",
            "mood": "focused",
            "bpm": 120,
            "duration_seconds": 60,
            "description": "playlist needs refill",
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "queued"
    assert body["provider"] != "pool"
    assert len(body["pool_entries"]) == 5
    assert len(called_task_ids) == routes.BURST_REFILL_MAX_TASKS
    assert body["task_id"] == called_task_ids[0]


def test_dispatch_generation_burst_refill_respects_small_deficit(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes, "find_best_entries", lambda *args, **kwargs: [_fake_pool_entry(i) for i in range(18)])

    called = {"count": 0}

    def _delay(*args, **kwargs):
        called["count"] += 1

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    resp = client.post(
        "/music/generate",
        headers=headers,
        json={
            "user_id": user_id,
            "activity_id": activity_id,
            "mode": "running",
            "mood": "focused",
            "bpm": 120,
            "duration_seconds": 60,
            "description": "playlist needs two tracks",
        },
    )
    assert resp.status_code == 200
    assert called["count"] == 2


def test_dispatch_generation_acestep_uses_provider_specific_burst_cap(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    monkeypatch.setattr(routes, "find_best_entries", lambda *args, **kwargs: [_fake_pool_entry(i) for i in range(5)])
    monkeypatch.setattr(routes, "ACESTEP_BURST_REFILL_MAX_TASKS", 1)

    class _FakeProvider:
        name = "acestep"

    monkeypatch.setattr(routes, "get_music_provider", lambda: _FakeProvider())

    called = {"count": 0}

    def _delay(*args, **kwargs):
        called["count"] += 1

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    resp = client.post(
        "/music/generate",
        headers=headers,
        json={
            "user_id": user_id,
            "activity_id": activity_id,
            "mode": "running",
            "mood": "focused",
            "bpm": 120,
            "duration_seconds": 60,
            "description": "acestep burst cap",
        },
    )
    assert resp.status_code == 200
    assert called["count"] == 1


def test_generate_music_prompt_keeps_custom_style_and_structured_context(client, monkeypatch):
    headers, user_id, activity_id = _register_and_start(client)

    captured_prompts: list[str] = []

    def _delay(_task_id, prompt, *_args, **_kwargs):
        captured_prompts.append(prompt)

    monkeypatch.setattr(routes.generate_music_task, "delay", _delay)

    resp = client.post(
        "/music/generate",
        headers=headers,
        json={
            "user_id": user_id,
            "activity_id": activity_id,
            "mode": "reading",
            "mood": "calm",
            "bpm": 70,
            "duration_seconds": 90,
            "instrumental": True,
            "description": "古风安静阅读，不要鼓点太重",
        },
    )

    assert resp.status_code == 200
    assert captured_prompts
    prompt = captured_prompts[0]
    assert "古风" in prompt
    assert "mode=reading" in prompt
    assert "mood=calm" in prompt
    assert "bpm=70" in prompt
    assert "duration=90s" in prompt


def test_activity_history_returns_timezone_aware_timestamps(client):
    headers, _user_id, activity_id = _register_and_start(client)

    stop = client.post(
        "/activities/stop",
        headers=headers,
        json={"activity_id": activity_id, "duration_seconds": 120, "distance_km": 1.2},
    )
    assert stop.status_code == 200

    history = client.get("/activities/history", headers=headers)
    assert history.status_code == 200
    items = history.json()["items"]
    assert items

    started_at = items[0]["started_at"]
    ended_at = items[0]["ended_at"]

    assert started_at.endswith("+00:00") or started_at.endswith("Z")
    assert ended_at.endswith("+00:00") or ended_at.endswith("Z")
