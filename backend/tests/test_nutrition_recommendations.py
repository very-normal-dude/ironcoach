import json
from datetime import timedelta

import pytest

from app.services.intelligence.nutrition_snapshot import HEADER
from tests.test_api import client, register_and_login
from tests.test_macronutrients import PROFILE, TODAY

BASE = "/intelligence/nutrition"
HISTORY = BASE + "/recommendations"


@pytest.mark.parametrize("decision", ["accepted", "rejected"])
def test_personal_snapshot_lifecycle(client, decision):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@example.org")
    body = PROFILE | {"today": str(TODAY), "activity_stable": True, "goal": "maintain",
                      "resistance_training": False}
    p = client.post(BASE + "/macronutrients", headers=owner, json=body)
    receipt = {"receipt": p.headers[HEADER]}
    assert client.get(HISTORY, headers=owner).json() == []
    assert client.post(HISTORY, json=receipt).status_code == 401
    assert client.post(HISTORY, headers=other, json=receipt).status_code == 404
    assert client.post(HISTORY, headers=owner, json={"receipt":"invalid"}).status_code == 422
    saved = client.post(HISTORY, headers=owner, json=receipt).json()
    path = f"{HISTORY}/{saved['id']}"
    assert client.post(HISTORY, headers=owner, json=receipt).json() == saved
    s = saved["snapshot"]
    assert s["ranges"] == p.json()["ranges"]
    assert s["source"] == "initial" and s["versions"]["macros"] == "0.4.0"
    assert s["balance_start"] == str(TODAY - timedelta(days=14))
    for key in ("pregnant_or_lactating", "eating_disorder_risk", "other_contraindication", "weight_kg", "median_g"):
        assert key not in json.dumps(saved)
    # A new preview with different inputs does not overwrite the original result.
    p2 = client.post(BASE + "/initial-estimate", headers=owner, json=PROFILE | {"weight_kg": 75})
    saved2 = client.post(HISTORY, headers=owner, json={"receipt":p2.headers[HEADER]}).json()
    assert saved2["snapshot"]["initial_kcal"] != s["initial_kcal"]
    assert client.get(HISTORY, headers=owner, params={"before_id":saved2["id"]}).json() == [saved]
    assert client.get(HISTORY, headers=other).json() == []
    assert client.get(path, headers=other).status_code == 404
    assert client.put(path + "/feedback", headers=other, json={"feedback":decision}).status_code == 404
    assert client.delete(path, headers=other).status_code == 404
    profile = client.get("/auth/me", headers=owner).json()
    feedback = client.put(path + "/feedback", headers=owner, json={"feedback":decision}).json()
    assert feedback["feedback"] == decision and feedback["feedback_at"] and feedback["snapshot"] == s
    assert client.put(path + "/feedback", headers=owner, json={"feedback":decision}).json() == feedback
    opposite = "rejected" if decision == "accepted" else "accepted"
    assert client.put(path + "/feedback", headers=owner, json={"feedback":opposite}).status_code == 409
    assert client.get("/auth/me", headers=owner).json() == profile
    assert client.delete(path, headers=owner).status_code == 204
    assert client.get(path, headers=owner).status_code == 404
    assert client.post(HISTORY, headers=owner, json=receipt).status_code == 410
    assert client.get(HISTORY, headers=owner).json() == [saved2]


def test_declines_have_no_save_receipt(client):
    owner = register_and_login(client)
    bodies = [
        ("initial-estimate", PROFILE | {"pregnant_or_lactating": True}),
        ("adaptive-estimate", PROFILE | {"today":str(TODAY), "activity_stable": True}),
        ("macronutrients", PROFILE | {"today":str(TODAY), "goal":None}),
    ]
    for path, body in bodies:
        result = client.post(f"{BASE}/{path}", headers=owner, json=body)
        assert result.is_success and HEADER not in result.headers
    assert client.get(HISTORY, headers=owner).json() == []

def test_simultaneous_saves_share_one_record(tmp_path):
    from concurrent.futures import ThreadPoolExecutor
    from threading import Barrier

    from fastapi.testclient import TestClient
    from sqlalchemy import create_engine
    from sqlalchemy.orm import Session

    from app.database import Base, get_db
    from app.main import app

    engine = create_engine(f"sqlite:///{tmp_path / 'retry.db'}")
    Base.metadata.create_all(engine)
    def database():
        with Session(engine) as db:
            yield db

    app.dependency_overrides[get_db] = database
    try:
        api = TestClient(app)
        owner = register_and_login(api)
        p = api.post(BASE + "/initial-estimate", headers=owner, json=PROFILE)
        barrier = Barrier(2)
        def save_once():
            barrier.wait(timeout=10)
            r = api.post(HISTORY, headers=owner, json={"receipt":p.headers[HEADER]})
            assert r.status_code == 200
            return r.json()
        with ThreadPoolExecutor(max_workers=2) as pool:
            first, second = [pool.submit(save_once) for _ in range(2)]
            assert first.result(timeout=20) == second.result(timeout=20)
        assert len(api.get(HISTORY, headers=owner).json()) == 1
    finally:
        app.dependency_overrides.pop(get_db)
        engine.dispose()
