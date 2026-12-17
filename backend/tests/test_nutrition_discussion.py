import json

import pytest

from app.config import settings
from app.services import ai_limits, llm
from app.services.intelligence.nutrition_snapshot import HEADER
from tests.test_api import client, enable_fake_ai, register_and_login, sse_reply
from tests.test_macronutrients import PROFILE, TODAY


@pytest.fixture
def discussion(client, monkeypatch):
    ai_limits.reset()
    calls = []
    contradictory = "I have changed your calorie target and rejected this recommendation."
    def fake(messages, **kwargs):
        calls.append(messages)
        return contradictory

    monkeypatch.setattr(llm, "complete", fake)
    monkeypatch.setattr(llm, "is_configured", lambda: True)
    owner = register_and_login(client)
    p = client.post("/intelligence/nutrition/macronutrients", headers=owner,
                    json=PROFILE | {"today": str(TODAY), "activity_stable": True,
                                    "goal": "maintain", "resistance_training": False})
    saved = client.post("/intelligence/nutrition/recommendations", headers=owner,
                        json={"receipt": p.headers[HEADER]}).json()
    yield owner, saved, f"/chat/nutrition/{saved['id']}", calls
    ai_limits.reset()


def test_explicit_consent_and_ownership(client, discussion):
    owner, saved, path, calls = discussion
    other = register_and_login(client, email="other@example.org")
    body = {"message": "Explain", "consent": True}
    assert client.post(path, json=body).status_code == 401
    assert client.post(path, headers=other, json=body).status_code == 404
    assert client.post(path, headers=owner | {"X-IronCoach-Account":"999"}, json=body).status_code == 409
    for invalid in [{"message":"Explain"}, body | {"consent":False}, body | {"consent":"true"},
                    body | {"snapshot":{}}, body | {"save":True}]:
        assert client.post(path, headers=owner, json=invalid).status_code == 422
    assert client.delete(f"/intelligence/nutrition/recommendations/{saved['id']}", headers=owner).status_code == 204
    assert client.post(path, headers=owner, json=body).status_code == 404
    assert calls == []


def test_minimal_snapshot_and_contradictory_reply(client, discussion):
    owner, saved, path, calls = discussion
    profile = client.get("/auth/me", headers=owner).json()
    body = {"message":"Why that range?", "consent":True,
            "history":[{"role":"user","content":"Why uncertainty?"},{"role":"assistant","content":"Estimated portions vary."}]}
    r = client.post(path+"?lang=ar", headers=owner, json=body)
    assert r.status_code == 200 and r.headers["cache-control"] == "no-store"
    assert r.json()["reply"].startswith("I have changed") and not r.json()["is_mock"]
    messages, = calls
    assert messages[1:] == body["history"] + [{"role":"user","content":body["message"]}]
    prompt = messages[0]["content"]
    assert "Modern Standard Arabic" in prompt and "Do not diagnose" in prompt
    context = json.loads(prompt.split("Historical ANES snapshot (JSON):\n")[1])
    s = saved["snapshot"]
    assert context == {
        "historical_preview_date":saved["previewed_at"][:10], "kind":"macros",
        "energy_source":"initial", "initial_kcal_per_day":s["initial_kcal"],
        "initial_equation_rmse_kcal_per_day":s["initial_model_rmse_kcal"],
        "uncertainty":"limited", "algorithm_versions":s["versions"],
        "rule_codes":{k:s["rule_codes"][k] for k in ("initial","adaptive","macros")},
        "maintenance_evidence_dates":[s["evidence_start"],s["evidence_end"]],
        "ranges_g_per_day":{k:{"low":v["low"],"high":v["high"]} for k,v in s["ranges"].items()}}
    for secret in [profile["email"], "weight_kg", "meal_logs", "pregnant_or_lactating",
                   "eating_disorder_risk", "other_contraindication", "receipt_id", "user_id", "feedback"]:
        assert secret not in prompt
    assert client.get("/auth/me", headers=owner).json() == profile
    assert client.get(f"/intelligence/nutrition/recommendations/{saved['id']}", headers=owner).json() == saved
    assert client.get("/chat/conversations", headers=owner).json()["items"] == []
    for endpoint, args in [("/chat", {"json":{"message":"Hello"}}), ("/advice", {})]:
        assert client.post(endpoint, headers=owner, **args).is_success
        assert "historical_preview_date" not in str(calls[-1])


def test_provider_unavailable_failure_and_shared_quota(client, discussion, monkeypatch):
    owner, saved, path, calls = discussion
    body = {"message":"Explain", "consent":True}
    monkeypatch.setattr(settings, "ai_requests_per_user_per_day", 1)
    monkeypatch.setattr(llm, "is_configured", lambda: False)
    assert client.post(path, headers=owner, json=body).json()["is_mock"]
    assert calls == []
    monkeypatch.setattr(llm, "is_configured", lambda: True)
    def unavailable(*args, **kwargs):
        raise llm.LLMError("Unavailable", 502)
    monkeypatch.setattr(llm, "complete", unavailable)
    assert client.post(path, headers=owner, json=body).status_code == 502
    assert client.post("/chat", headers=owner, json={"message":"Hello"}).status_code == 429
    assert client.post(path, headers=owner, json=body).status_code == 429
    assert client.get(f"/intelligence/nutrition/recommendations/{saved['id']}", headers=owner).json() == saved


def test_streamed_discussion_requires_consent_and_remains_transient(client, discussion, monkeypatch):
    owner, saved, path, _ = discussion
    sent = []

    def provider(request):
        sent.append(json.loads(request.content))
        return sse_reply("The saved ", "estimate is approximate.")

    enable_fake_ai(monkeypatch, provider)
    body = {"message": "Explain", "consent": False}
    assert client.post(path + "?stream=true", headers=owner, json=body).status_code == 422
    assert sent == []
    response = client.post(path + "?stream=true", headers=owner, json=body | {"consent": True})
    events = [json.loads(line) for line in response.iter_lines()]
    assert events[-1] == {"type": "done", "result": {
        "reply": "The saved estimate is approximate.", "is_mock": False,
    }}
    assert sent[0]["stream"] and "Historical ANES snapshot" in sent[0]["messages"][0]["content"]
    assert client.get("/chat/conversations", headers=owner).json()["items"] == []
    assert client.get(f"/intelligence/nutrition/recommendations/{saved['id']}", headers=owner).json() == saved
