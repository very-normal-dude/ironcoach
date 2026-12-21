import json
from datetime import date, timedelta

from app.services.intelligence.nutrition_snapshot import HEADER
from tests.test_api import (
    add_global_food, ai_ok, client, enable_fake_ai, register_and_login, sse_reply,
)
from tests.test_macronutrients import PROFILE


def test_personal_context_consent_current_data_and_account_isolation(client, monkeypatch):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@example.org")
    assert client.patch("/auth/me", headers=owner, json={
        "display_name": "Private Name", "height_cm": 175, "weight_kg": 75,
        "goal": "build_muscle",
    }).status_code == 200
    today = date.today()
    for kg, day in [(73, today - timedelta(days=7)), (72, today)]:
        assert client.post("/bodyweights", headers=owner, json={
            "date": str(day), "weight_kg": kg,
        }).status_code == 201
    assert client.patch("/auth/me", headers=other, json={"height_cm": 199}).status_code == 200
    food_id = add_global_food("Rice", 130, 2.7, 28, 0.3)
    assert client.post("/meals", headers=owner, json={"food_id": food_id, "quantity_g": 200}).status_code == 201
    exercise = client.get("/exercises").json()[0]["id"]
    assert client.post("/workouts", headers=owner, json={
        "sets": [{"exercise_id": exercise, "weight_kg": 50, "reps": 8}],
    }).status_code == 201
    preview = client.post("/intelligence/nutrition/initial-estimate", headers=owner, json=PROFILE)
    assert preview.status_code == 200
    receipt = preview.headers[HEADER]
    sent = []
    enable_fake_ai(monkeypatch, lambda request: (
        sent.append(json.loads(request.content)["messages"][0]["content"]), ai_ok("OK")
    )[1])
    body = {"message": "كم احتاج سعرة للمحافظة على وزني؟", "experience_level": "advanced"}
    assert client.post("/chat", headers=owner, json=body).status_code == 200
    assert "personal_context" not in sent[-1]
    assert client.post("/chat", headers=owner, json=body | {"nutrition_receipt": receipt}).status_code == 422
    assert client.post("/chat", headers=other, json=body | {
        "share_personal_context": True, "nutrition_receipt": receipt,
    }).status_code == 404
    assert client.post("/chat?lang=ar", headers=owner, json=body | {
        "share_personal_context": True, "nutrition_receipt": receipt,
    }).status_code == 200
    context = json.loads(sent[-1].split("User data summary (JSON):\n", 1)[1])["personal_context"]
    assert context["profile"]["current_weight_kg"] == 72
    assert context["profile"]["profile_weight_kg"] == 75
    assert context["profile"]["height_cm"] == 175
    assert context["profile"]["weight_change_kg"] == -1
    assert context["experience_level_from_device"] == "advanced"
    assert context["training"]["exercise_count"] == 1
    assert context["nutrition"]["today_logged_totals"]["calories"] == 260
    assert context["nutrition"]["fresh_anes"]["estimated_maintenance_kcal_per_day"] == (
        preview.json()["estimated_maintenance_kcal_per_day"]
    )
    for private in ["Private Name", "a@test.com", "other@example.org", receipt, "pregnant_or_lactating"]:
        assert private not in sent[-1]
    assert client.post("/chat", headers=other, json=body | {"share_personal_context": True}).status_code == 200
    other_context = json.loads(sent[-1].split("User data summary (JSON):\n", 1)[1])["personal_context"]
    assert other_context["profile"]["height_cm"] == 199
    assert other_context["nutrition"]["today_logged_totals"] is None
    assert other_context["training"]["exercise_count"] == 0


def test_personal_context_refreshes_in_saved_streaming_chat(client, monkeypatch):
    headers = register_and_login(client)
    preview = client.post("/intelligence/nutrition/initial-estimate", headers=headers, json=PROFILE)
    assert client.post("/intelligence/nutrition/recommendations", headers=headers, json={
        "receipt": preview.headers[HEADER],
    }).status_code == 200
    contexts = []

    def provider(request):
        messages = json.loads(request.content)["messages"]
        contexts.append(json.loads(messages[0]["content"].split("User data summary (JSON):\n", 1)[1]))
        return sse_reply("OK")

    enable_fake_ai(monkeypatch, provider)
    body = {"message": "What is my maintenance?", "share_personal_context": True}
    response = client.post("/chat?stream=true", headers=headers, json=body | {"save": True})
    conversation = json.loads(response.text.splitlines()[-1])["result"]["conversation_id"]
    first = contexts[-1]["personal_context"]
    assert first["profile"]["current_weight_kg"] is None
    assert first["nutrition"]["latest_saved_anes"]["historical"] is True
    assert first["nutrition"]["latest_saved_anes"]["estimated_maintenance_kcal_per_day"] == (
        preview.json()["estimated_maintenance_kcal_per_day"]
    )
    assert client.patch("/auth/me", headers=headers, json={"weight_kg": 79}).status_code == 200
    assert client.post("/chat?stream=true", headers=headers, json=body | {
        "conversation_id": conversation,
    }).status_code == 200
    assert contexts[-1]["personal_context"]["profile"]["current_weight_kg"] == 79
    assert client.post("/chat?stream=true", headers=headers, json={
        "message": "Hello", "conversation_id": conversation,
    }).status_code == 200
    assert "personal_context" not in contexts[-1]
