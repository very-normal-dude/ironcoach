from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from app.database import Base, get_db
from app.main import app
from app.models import PasswordResetCode
from app.services import password_reset
from app.services.reset_mail import get_reset_mailer

EMAIL = "test@example.org"
REQUEST = "/auth/password-reset/request"
CONFIRM = "/auth/password-reset/confirm"
PASSWORD = "new-password123"


@pytest.fixture
def recovery(tmp_path, monkeypatch):
    engine = create_engine(f"sqlite:///{tmp_path / 'recovery.db'}")
    Base.metadata.create_all(engine)
    sessions = sessionmaker(engine)
    sent = []
    clock = [10_000]

    def database():
        with sessions() as db:
            yield db

    monkeypatch.setitem(app.dependency_overrides, get_db, database)
    monkeypatch.setitem(app.dependency_overrides, get_reset_mailer, lambda: lambda *args: sent.append(args))
    monkeypatch.setattr(password_reset, "time", type("Clock", (), {"time": staticmethod(lambda: clock[0])}))
    client = TestClient(app, client=("198.51.100.10", 12345))
    assert client.post("/auth/register", json={"age": 30, "accepted_terms": True, "email": EMAIL, "password": "old-password"}).status_code == 201
    yield client, sent, clock, sessions
    engine.dispose()


def login(client, password):
    return client.post("/auth/login", data={"username": EMAIL, "password": password})


def confirm(client, code, **changes):
    return client.post(CONFIRM, json={"email": EMAIL, "code": code, "new_password": PASSWORD} | changes)


def test_change_password(recovery):
    client, sent, _, _ = recovery
    path = "/auth/change-password"
    token = login(client, "old-password").json()["access_token"]
    auth = {"Authorization": f"Bearer {token}"}
    body = {"current_password": "old-password", "new_password": PASSWORD}
    assert client.post(path, json=body).status_code == 401
    assert client.post(path, headers=auth, json=body | {"current_password": "wrong"}).status_code == 400
    for password, status in [("old-password", 409), ("x7!q", 422), ("a"*65, 422), ("ب"*37, 422)]:
        response = client.post(path, headers=auth, json=body | {"new_password": password})
        assert response.status_code == status
        assert password not in response.text

    client.post(REQUEST, json={"email": EMAIL})
    result = client.post(path, headers=auth, json=body)
    assert result.status_code == 200
    fresh = result.json()["access_token"]
    assert client.get("/auth/me", headers={"Authorization": f"Bearer {fresh}"}).status_code == 200
    assert client.get("/auth/me", headers=auth).status_code == 401
    assert confirm(client, sent[0][1]).status_code == 400
    assert login(client, "old-password").status_code == 401
    assert login(client, PASSWORD).status_code == 200


def test_generic_request_and_single_use_session_revocation(recovery):
    client, sent, _, sessions = recovery
    old_token = login(client, "old-password").json()["access_token"]
    auth = {"Authorization": f"Bearer {old_token}"}
    assert client.get("/auth/me", headers=auth).status_code == 200

    unknown = client.post(REQUEST, json={"email": "missing@example.org"})
    known = client.post(REQUEST, json={"email": EMAIL.upper()})
    assert unknown.status_code == known.status_code == 202
    assert unknown.json() == known.json()
    (recipient, code), = sent
    assert recipient == EMAIL and len(code) == 6 and code.isascii() and code.isdigit()
    with sessions() as db:
        stored = db.query(PasswordResetCode).one()
        assert stored.digest != code
        assert stored.expires_at == 10_600

    assert confirm(client, code, new_password="😀" * 25).status_code == 400
    assert confirm(client, code).status_code == 204
    assert confirm(client, code).status_code == 400
    assert client.get("/auth/me", headers=auth).status_code == 401
    assert login(client, "old-password").status_code == 401
    new_token = login(client, PASSWORD).json()["access_token"]
    assert client.get("/auth/me", headers={"Authorization": f"Bearer {new_token}"}).status_code == 200


def test_cooldown_resend_expiry_and_guess_limit(recovery):
    client, sent, clock, _ = recovery
    client.post(REQUEST, json={"email": EMAIL})
    code = sent[-1][1]
    client.post(REQUEST, json={"email": EMAIL})
    assert len(sent) == 1
    clock[0] += 60
    client.post(REQUEST, json={"email": EMAIL})
    replacement = sent[-1][1]
    assert replacement != code
    bad = confirm(client, code)
    assert bad.status_code == 400
    unknown = confirm(client, replacement, email="missing@example.org")
    assert bad.json() == unknown.json()
    for _ in range(4):
        assert confirm(client, code).status_code == 400
    assert confirm(client, replacement).status_code == 400

    clock[0] += 60
    client.post(REQUEST, json={"email": EMAIL})
    clock[0] += 600
    assert confirm(client, sent[-1][1]).status_code == 400


def test_database_rate_limits_apply_to_ip_and_account(recovery):
    client, sent, clock, sessions = recovery
    for attempt in range(6):
        other_ip = TestClient(app, client=(f"198.51.100.{attempt + 11}", 12345))
        assert other_ip.post(REQUEST, json={"email": EMAIL}).status_code == 202
        clock[0] += 60
    assert len(sent) == 5
    clock[0] += 3600
    for attempt in range(20):
        assert client.post(REQUEST, json={"email": f"unknown{attempt}@example.org"}).status_code == 202
    assert client.post(REQUEST, json={"email": EMAIL}).status_code == 202
    assert len(sent) == 5

    with sessions() as db:
        for attempt in range(15):
            assert password_reset.allow(db, "confirm", EMAIL, f"192.0.2.{attempt}")
        assert not password_reset.allow(db, "confirm", EMAIL, "192.0.2.100")
        for attempt in range(60):
            assert password_reset.allow(db, "confirm", f"person{attempt}@example.org", "192.0.2.101")
        assert not password_reset.allow(db, "confirm", "other@example.org", "192.0.2.101")
        db.commit()


def test_simultaneous_confirmations_only_one_can_succeed(recovery):
    client, sent, _, _ = recovery
    client.post(REQUEST, json={"email": EMAIL})
    code = sent[-1][1]
    barrier = Barrier(2)

    def try_confirm():
        barrier.wait(timeout=5)
        return confirm(client, code).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        results = [pool.submit(try_confirm) for _ in range(2)]
        assert sorted(result.result(timeout=10) for result in results) == [204, 400]


def test_validation_does_not_echo_credentials(recovery):
    client, _, _, _ = recovery
    response = confirm(client, ["sample-code"], new_password={"value": "sample-password"})
    assert response.status_code == 422
    assert "sample-code" not in response.text
    assert "sample-password" not in response.text
