import json
from datetime import date, timedelta

import pytest

from app.services import llm, ai_limits
from app.services.intelligence.nutrition_snapshot import HEADER
from tests.test_api import client, register_and_login, isolate_ai
from tests.test_macronutrients import PROFILE, TODAY


def preview(client, headers):
    result = client.post("/intelligence/nutrition/macronutrients", headers=headers,
                         json=PROFILE | {"today": str(TODAY), "activity_stable": True,
                                         "goal": "build_muscle", "resistance_training": True})
    assert result.status_code == 200
    return result.headers[HEADER]


def test_ates_reassesses_recent_sessions_without_saving(client):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@test.org")
    eid = client.get("/exercises", params={"q": "Barbell Bench Press"}).json()[0]["id"]
    targets = dict(weight_kg=60, increment_kg=2.5, target_min=6, target_max=10, working_sets=3)
    saved = client.post(f"/intelligence/training/{eid}/recommendations", headers=owner, json=targets).json()
    assert saved["recommendation"]["decision"] == "insufficient_data"

    def log(days, pain=False):
        work = dict(exercise_id=eid, weight_kg=60, reps=10, set_type="working",
                    rir=2, technique_ok=True, pain_reported=pain)
        assert client.post("/workouts", headers=owner, json={
            "date": str(date.today()-timedelta(days=days)), "sets": [work]*3}).status_code == 201

    def weekly(headers):
        r = client.post("/advice?lang=ar", headers=headers, json={"mode": "weekly"})
        assert r.status_code == 200, r.text
        assert "no-store" in r.headers["cache-control"]
        return r.json()

    log(7)
    assert "جلستين" in weekly(owner)["advice"]
    log(1)
    result = weekly(owner)
    assert result["is_mock"] and "62.5" in result["advice"]
    assert result["summary"]["expert_plan"]["ates"][0]["decision"] == "increase_weight"
    assert weekly(other)["summary"]["expert_plan"]["ates"] == []
    log(0, pain=True)
    reviewed = weekly(owner)
    assert "62.5" not in reviewed["advice"] and "ألم" in reviewed["advice"]
    assert client.get("/intelligence/recommendations", headers=owner).json() == [saved]
    client.patch(f"/intelligence/recommendations/{saved['id']}/feedback", headers=owner, json={"feedback":"rejected"})
    assert weekly(owner)["summary"]["expert_plan"]["ates"] == []


def test_weekly_anes_consent_and_provider_boundary(client, monkeypatch):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@test.org")
    token = preview(client, owner)
    payload = {"mode": "weekly", "nutrition_receipt": token, "consent": True}
    calls = []
    monkeypatch.setattr(llm, "is_configured", lambda: True)

    def answer(messages, **kwargs):
        calls.append(messages)
        return '["ranges","log"]'

    monkeypatch.setattr(llm, "complete", answer)
    for data in (payload | {"consent": False}, payload | {"consent": "true"},
                 payload | {"nutrition_receipt":"forged"}, payload | {"kcal": 7000}):
        assert client.post("/advice", json=data, headers=owner).status_code == 422
    assert client.post("/advice", json=payload, headers=other).status_code == 404
    assert client.post("/advice", json=payload, headers=owner | {"X-IronCoach-Account":"999"}).status_code == 409
    assert not calls
    r = client.post("/advice?stream=true", headers=owner, json=payload)
    events = [json.loads(line) for line in r.text.splitlines()]
    result = events[-1]["result"]
    assert "".join(e["text"] for e in events[:-1]) == result["advice"]
    assert "2167" in result["advice"] and "112" in result["advice"]
    assert result["summary"]["expert_plan"]["mode"] == "ai"
    assert len(calls) == 1
    sent = json.dumps(calls[0])
    assert "2167" in sent
    for private in ("@test", "pregnant", "eating_disorder", "weight_kg", "height_cm", token):
        assert private not in sent
    training_only = client.post("/advice?lang=en", headers=owner, json={"mode":"weekly"})
    assert "automatic nutrition setup in Settings" in training_only.json()["advice"]
    assert "anes" not in json.loads(calls[-1][-1]["content"])
    assert not client.get("/intelligence/nutrition/recommendations", headers=owner).json()


@pytest.mark.parametrize("raw", ["Increase to 900kg", '["log", "invent"]', '{"weight": 900}'])
def test_untrusted_planner_cannot_invent_targets(client, monkeypatch, raw):
    headers = register_and_login(client)
    monkeypatch.setattr(llm, "is_configured", lambda: True)
    monkeypatch.setattr(llm, "complete", lambda *a, **kw: raw)
    r = client.post("/advice?stream=true", json={"mode":"weekly"}, headers=headers)
    assert "900" not in r.text and "invent" not in r.text
    assert json.loads(r.text.splitlines()[-1])["result"]["summary"]["expert_plan"]["mode"] == "rules"

