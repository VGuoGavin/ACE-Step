def test_activity_and_music_history(client):
    auth = client.post(
        "/auth/register",
        json={"email": "history@example.com", "password": "secret123"},
    ).json()

    headers = {"Authorization": f"Bearer {auth['access_token']}"}
    user_id = auth["user_id"]

    start = client.post(
        "/activities/start",
        headers=headers,
        json={"user_id": user_id, "activity_type": "running"},
    )
    assert start.status_code == 200
    activity_id = start.json()["activity_id"]

    stop = client.post(
        "/activities/stop",
        headers=headers,
        json={"activity_id": activity_id, "duration_seconds": 1200, "distance_km": 2.4},
    )
    assert stop.status_code == 200

    hist = client.get("/activities/history?page=1&page_size=10", headers=headers)
    assert hist.status_code == 200
    assert hist.json()["total"] >= 1

    music = client.post(
        "/music/generate",
        headers=headers,
        json={"user_id": user_id, "mode": "working", "mood": "focus"},
    )
    assert music.status_code == 200

    tasks = client.get("/music/history?page=1&page_size=10", headers=headers)
    assert tasks.status_code == 200
    assert tasks.json()["total"] >= 1
