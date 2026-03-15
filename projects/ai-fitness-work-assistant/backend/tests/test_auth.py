from app.core.security import hash_password, verify_password


def test_password_hash_roundtrip():
    hashed = hash_password("strong-password")
    assert verify_password("strong-password", hashed)
    assert not verify_password("wrong", hashed)


def test_register_and_login(client):
    register = client.post(
        "/auth/register",
        json={"email": "tester@example.com", "password": "secret123", "display_name": "Tester"},
    )
    assert register.status_code == 200

    login = client.post(
        "/auth/login",
        json={"email": "tester@example.com", "password": "secret123"},
    )
    assert login.status_code == 200
    body = login.json()
    assert body["access_token"]
    assert body["token_type"] == "bearer"
