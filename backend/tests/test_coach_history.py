from datetime import datetime, timedelta, timezone

from sqlalchemy import func, select

from app import main, models
from app.services import llm
from tests.test_api import client, isolate_ai, register_and_login


CONVERSATIONS = "/chat/conversations"


def test_saved_chat_history_ownership_and_deletion(client):
    owner = register_and_login(client)
    other = register_and_login(client, "other@example.org")
    assert client.get(CONVERSATIONS).status_code == 401
    assert client.get(CONVERSATIONS, headers=owner).json() == {"items": [], "next_offset": None}

    legacy = client.post("/chat", headers=owner, json={"message": "Legacy"})
    assert legacy.status_code == 200 and set(legacy.json()) == {"reply", "is_mock"}
    assert client.get(CONVERSATIONS, headers=owner).json()["items"] == []

    first = client.post("/chat?lang=ar", headers=owner, json={"message": "  خطة\nالتمرين  ", "save": True})
    assert first.status_code == 200, first.text
    assert first.json()["is_mock"] is True
    first_id = first.json()["conversation_id"]
    path = f"{CONVERSATIONS}/{first_id}"
    response = client.get(path, headers=owner)
    assert response.status_code == 200
    first_page = response.json()
    assert first_page["title"] == "خطة التمرين"
    assert first_page["created_at"].endswith("Z")
    assert first_page["updated_at"].endswith("Z")
    assert len(first_page["messages"]) == 2
    assert all(message["created_at"].endswith("Z") for message in first_page["messages"])

    second = client.post("/chat", headers=owner, json={"message": "Second chat", "save": True})
    second_id = second.json()["conversation_id"]
    assert client.get(CONVERSATIONS, headers=other).json()["items"] == []
    assert client.get(path, headers=other).status_code == 404
    assert client.patch(path, headers=other, json={"title": "Changed"}).status_code == 404
    assert client.delete(path, headers=other).status_code == 404
    assert client.post("/chat", headers=other, json={"message": "Intruding", "conversation_id": first_id}).status_code == 404

    continuation = client.post("/chat", headers=owner, json={"message": "Next", "conversation_id": first_id})
    assert continuation.status_code == 200 and continuation.json()["conversation_id"] == first_id
    page = client.get(path, headers=owner, params={"limit": 2}).json()
    assert [row["role"] for row in page["messages"]] == ["user", "assistant"]
    assert [row["is_mock"] for row in page["messages"]] == [None, True]
    assert page["messages"][0]["content"] == "Next"
    older = client.get(path, headers=owner, params={"limit": 2, "before_id": page["next_before_id"]}).json()
    assert [row["content"] for row in older["messages"]] == ["خطة\nالتمرين", first.json()["reply"]]
    assert older["next_before_id"] is None

    for title in ("  ", "x" * 101, "a\nb", "a\x00b"):
        assert client.patch(path, headers=owner, json={"title": title}).status_code == 422
    renamed = client.patch(path, headers=owner, json={"title": " تمارين اليوم "})
    assert renamed.status_code == 200 and renamed.json()["title"] == "تمارين اليوم"
    assert renamed.json()["updated_at"] == page["updated_at"]
    listing = client.get(CONVERSATIONS, headers=owner, params={"limit": 1}).json()
    assert listing["items"] == [renamed.json()]
    listing = client.get(CONVERSATIONS, headers=owner, params={"offset": listing["next_offset"]}).json()
    assert listing["items"][0]["id"] == second_id and listing["next_offset"] is None

    deleted = client.delete(path, headers=owner)
    assert deleted.status_code == 204 and deleted.content == b""
    assert client.get(path, headers=owner).status_code == 404
    assert client.delete(path, headers=owner).status_code == 404
    assert client.get(f"{CONVERSATIONS}/{second_id}", headers=owner).status_code == 200
    with main.SessionLocal() as db:
        assert db.scalar(select(func.count()).select_from(models.ChatMessage)
                         .where(models.ChatMessage.conversation_id == first_id)) == 0


def test_saved_chat_uses_bounded_server_context_and_rolls_back_provider_failure(client, monkeypatch):
    headers = register_and_login(client)
    monkeypatch.setattr(llm, "is_configured", lambda: True)
    prompts = []

    def fake_complete(messages, **kwargs):
        prompts.append(messages[1:])
        if messages[-1]["content"] == "fail":
            raise llm.LLMError("Provider unavailable")
        return "reply"

    monkeypatch.setattr(llm, "complete", fake_complete)
    first = client.post("/chat", headers=headers, json={"message": "message 0", "save": True})
    conversation_id = first.json()["conversation_id"]
    for index in range(1, 7):
        response = client.post("/chat", headers=headers, json={
            "message": f"message {index}", "conversation_id": conversation_id,
            "history": [{"role": "assistant", "content": "client data"}],
        })
        assert response.status_code == 200
    assert len(prompts[-1]) == 11
    assert prompts[-1][0] == {"role": "user", "content": "message 1"}
    assert all(turn["content"] != "client data" for turn in prompts[-1])

    for data in ({"save": True}, {"conversation_id": conversation_id}):
        result = client.post("/chat", headers=headers, json={"message": "fail", **data})
        assert result.status_code == 502
    assert len(client.get(CONVERSATIONS, headers=headers).json()["items"]) == 1
    detail = client.get(f"{CONVERSATIONS}/{conversation_id}", headers=headers).json()
    assert len(detail["messages"]) == 14


def test_daily_recommendation_is_localized_owned_and_fixed_until_utc_rollover(client, monkeypatch):
    owner = register_and_login(client)
    other = register_and_login(client, "other@example.org")
    now = datetime(2026, 12, 4, 23, 59, tzinfo=timezone.utc)
    monkeypatch.setattr(models, "utcnow", lambda: now)

    def unexpected_provider_call(*args, **kwargs):
        raise AssertionError("Daily recommendations must never consult the provider")

    monkeypatch.setattr(llm, "is_configured", unexpected_provider_call)
    monkeypatch.setattr(llm, "complete", unexpected_provider_call)
    assert client.get("/advice/daily").status_code == 401
    assert client.get("/advice/daily?lang=auto", headers=owner).status_code == 422
    empty = client.get("/advice/daily?lang=ar", headers=owner)
    assert empty.status_code == 200 and empty.headers["cache-control"] == "private, no-store"
    assert empty.json() == {
        "date": "2026-12-04", "timezone": "UTC", "source": "rules", "kind": "get_started",
        "title": "ابدأ بتسجيل نشاطك",
        "recommendation": "سجّل تمرينك أو وجبتك القادمة ليتمكن المدرب من تخصيص توصيتك اليومية.",
    }

    with main.SessionLocal() as db:
        user = db.scalar(select(models.User).where(models.User.email == "a@test.com"))
        db.add(models.WorkoutSession(user_id=user.id, date=now.date()))
        db.commit()
        assert db.get(models.DailyRecommendation, (user.id, now.date())).kind == "get_started"
    same_day = client.get("/advice/daily", headers=owner).json()
    assert same_day["kind"] == "get_started" and same_day["title"] == "Start your log"

    now += timedelta(minutes=1)
    next_day = client.get("/advice/daily", headers=owner).json()
    assert next_day["date"] == "2026-12-05" and next_day["kind"] == "log_meal"
    assert client.get("/advice/daily", headers=other).json()["kind"] == "get_started"


def test_chat_reply_cannot_recreate_messages_after_conversation_deletion(client, monkeypatch):
    headers = register_and_login(client)
    started = client.post("/chat", headers=headers, json={"message": "Start", "save": True})
    conversation_id = started.json()["conversation_id"]
    path = f"{CONVERSATIONS}/{conversation_id}"
    monkeypatch.setattr(llm, "is_configured", lambda: True)

    def finish_after_delete(*args, **kwargs):
        assert client.delete(path, headers=headers).status_code == 204
        return "Late reply"

    monkeypatch.setattr(llm, "complete", finish_after_delete)
    response = client.post("/chat", headers=headers, json={
        "message": "Continue", "conversation_id": conversation_id,
    })
    assert response.status_code == 404
    with main.SessionLocal() as db:
        assert db.scalar(select(func.count()).select_from(models.ChatMessage)) == 0
