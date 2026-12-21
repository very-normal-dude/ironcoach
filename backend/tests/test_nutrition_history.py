from datetime import datetime, timedelta, timezone

import pytest

from app.services import coach
from tests.test_api import client, register_and_login  # noqa: F401


TODAY = datetime.now(timezone.utc).date()


def measurement(day=TODAY, weight=72):
    return {"date": day.isoformat(), "weight_kg": weight}


def day_meals(client, headers, day):
    return client.get("/meals", headers=headers, params={"date": day.isoformat()}).json()


def mark(client, headers, day, status, revision=None):
    if revision is None:
        revision = day_meals(client, headers, day)["meal_revision"]
    return client.put(f"/nutrition/days/{day}/completeness", headers=headers, json={
        "status": status, "today": TODAY.isoformat(), "meal_revision": revision,
    })


def add_food(client, headers):
    food = client.post("/foods", headers=headers, json={
        "name": "Stage 2 fixture", "calories": 100, "protein_g": 1, "carbs_g": 15, "fat_g": 4,
    })
    assert food.status_code == 201
    return food.json()["id"]


def add_meal(client, headers, food_id, day):
    meal = client.post("/meals", headers=headers, json={
        "food_id": food_id, "quantity_g": 100, "date": day.isoformat(),
    })
    assert meal.status_code == 201
    return meal.json()["id"]


def test_bodyweight_crud_dedup_validation_and_isolation(client):
    assert client.get("/bodyweights").status_code == 401
    owner = register_and_login(client)
    other = register_and_login(client, email="other@example.org")
    first = client.post("/bodyweights", headers=owner, json=measurement())
    assert first.status_code == 201
    row = first.json()
    assert client.post("/bodyweights", headers=owner, json=measurement()).json() == row
    assert client.get("/bodyweights", headers=other).json() == []
    path = f"/bodyweights/{row['id']}"
    assert client.get(path, headers=owner).json() == row
    assert client.get(path, headers=other).status_code == 404
    assert client.put(path, headers=other, json=measurement(weight=75)).status_code == 404
    assert client.delete(path, headers=other).status_code == 404
    assert client.post("/bodyweights", headers=owner, json=measurement(weight=0)).status_code == 422
    assert client.post("/bodyweights", headers=owner, json=measurement(TODAY + timedelta(days=2))).status_code == 422
    new_data = measurement(TODAY - timedelta(days=1), 75)
    new = client.put(path, headers=owner, json=new_data)
    assert new.status_code == 200 and new.json() == {"id": row["id"], **new_data}
    assert client.delete(path, headers=owner).status_code == 204
    assert client.get("/bodyweights", headers=owner).json() == []


def test_import_acknowledgment_survives_retry_and_deletion(client):
    owner = register_and_login(client)
    day = TODAY - timedelta(days=7)
    entries = [
        {"source_id": "first", **measurement(day, 72)},
        {"source_id": "duplicate-on-another-device", **measurement(day, 72)},
        {"source_id": "other-reading", **measurement(day, 71)},
    ]
    assert client.post("/bodyweights/import", headers=owner, json=entries[:1] * 2).status_code == 422
    wrong_scope = owner | {"X-IronCoach-Account": "999"}
    assert client.post("/bodyweights/import", headers=wrong_scope, json=entries).status_code == 409
    for _ in range(2):
        result = client.post("/bodyweights/import", headers=owner, json=entries)
        assert result.status_code == 200
        assert result.json()["acknowledged"] == [entry["source_id"] for entry in entries]
    measurements = client.get("/bodyweights", headers=owner).json()
    assert [row["weight_kg"] for row in measurements] == [72, 71]
    path = f"/bodyweights/{measurements[0]['id']}"
    assert client.put(path, headers=owner, json=measurement(day, 71)).status_code == 409
    assert client.delete(path, headers=owner).status_code == 204
    assert client.post("/bodyweights/import", headers=owner, json=entries).status_code == 200
    assert client.get("/bodyweights", headers=owner).json() == measurements[1:]


def test_meal_mutations_invalidate_confirmation_and_reject_stale_snapshot(client):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@example.org")
    food = add_food(client, owner)
    day = TODAY - timedelta(days=1)
    target = day - timedelta(days=1)
    empty = day_meals(client, owner, day)
    assert empty["completeness"] == "unknown"
    assert mark(client, owner, day, "complete").status_code == 422
    assert mark(client, owner, TODAY, "complete").status_code == 422
    assert mark(client, owner, TODAY + timedelta(days=1), "incomplete").status_code == 422
    assert mark(client, owner, day, "incomplete").json()["status"] == "incomplete"
    meal_id = add_meal(client, owner, food, day)
    assert day_meals(client, owner, day)["completeness"] == "incomplete"
    assert mark(client, owner, day, "complete", empty["meal_revision"]).status_code == 409
    assert mark(client, owner, day, "complete").status_code == 200
    assert day_meals(client, owner, day)["completeness"] == "complete"
    assert day_meals(client, other, day)["completeness"] == "unknown"

    add_meal(client, owner, food, target)
    assert mark(client, owner, target, "complete").status_code == 200
    edit = {"food_id": food, "quantity_g": 120, "date": target.isoformat()}
    assert client.put(f"/meals/{meal_id}", headers=other, json=edit).status_code == 404
    updated = client.put(f"/meals/{meal_id}", headers=owner, json=edit)
    assert updated.status_code == 200 and updated.json()["food"]["id"] == food
    assert day_meals(client, owner, day)["completeness"] == "unknown"
    assert day_meals(client, owner, target)["completeness"] == "unknown"
    assert mark(client, owner, target, "complete").status_code == 200
    assert client.delete(f"/meals/{meal_id}", headers=owner).status_code == 204
    assert day_meals(client, owner, target)["completeness"] == "unknown"
    assert mark(client, owner, target, "complete").status_code == 200
    add_meal(client, owner, food, target)
    assert day_meals(client, owner, target)["completeness"] == "unknown"
    assert mark(client, owner, target, "incomplete").status_code == 200
    assert mark(client, owner, target, "unknown").status_code == 200
    assert day_meals(client, owner, target)["completeness"] == "unknown"


def test_readiness_distinguishes_closed_days_and_uses_distinct_weight_dates(client):
    owner = register_and_login(client)
    other = register_and_login(client, email="other@example.org")
    path = f"/nutrition/readiness?today={TODAY}"
    assert client.get(path).status_code == 401
    empty = client.get(path, headers=owner).json()
    assert empty["unknown_intake_days"] == 28 and empty["weight_days"] == 0
    assert sorted(empty["rule_codes"]) == ["COMPLETE_INTAKE_COVERAGE_REQUIRED", "WEIGHT_COVERAGE_REQUIRED"]
    food_id = add_food(client, owner)
    first_day = TODAY - timedelta(days=28)
    for offset in range(28):
        day = first_day + timedelta(days=offset)
        if offset % 7 < 3:
            assert client.post("/bodyweights", headers=owner, json=measurement(day)).status_code == 201
        if offset % 7 < 6:
            add_meal(client, owner, food_id, day)
            assert mark(client, owner, day, "complete").status_code == 200
    assert client.post("/bodyweights", headers=owner, json=measurement(first_day, 74)).status_code == 201
    assert client.post("/bodyweights", headers=owner, json=measurement(TODAY)).status_code == 201
    add_meal(client, owner, food_id, TODAY)
    assert mark(client, owner, TODAY - timedelta(days=1), "incomplete").status_code == 200
    ready = client.get(path, headers=owner).json()
    assert ready["data_ready"] and ready["rule_codes"] == ["HISTORY_COVERAGE_MET"]
    assert ready["weight_days"] == 12 and ready["weight_span_days"] == 23
    assert ready["weight_days_by_week"] == [3] * 4
    assert ready["complete_intake_days_by_week"] == [6] * 4
    assert ready["complete_intake_days"] == 24
    assert ready["incomplete_intake_days"] == 1
    assert ready["unknown_intake_days"] == 3
    assert client.get(path, headers=other).json() == empty
    add_meal(client, owner, food_id, first_day)
    assert not client.get(path, headers=owner).json()["data_ready"]


@pytest.mark.parametrize("lang", ["en", "ar"])
def test_coach_provider_prompt_omits_private_summary(lang):
    prompt = coach.system_prompt(lang, {
        "weight_kg": 87.6, "age": 57, "nutrition": {"avg_daily_calories": 2423},
        "total_sets": 7,
    })
    assert "87.6" not in prompt and "2423" not in prompt and '"age"' not in prompt
    assert '"total_sets": 7' in prompt


def test_zero_energy_confirmation_is_visible_but_excluded_from_evidence(client):
    owner = register_and_login(client)
    food = client.post("/foods", headers=owner, json={
        "name": "Unsweetened tea", "calories": 0, "protein_g": 0, "carbs_g": 0, "fat_g": 0,
    })
    assert food.status_code == 201
    day = TODAY - timedelta(days=1)
    add_meal(client, owner, food.json()["id"], day)
    assert mark(client, owner, day, "complete").status_code == 200
    assert day_meals(client, owner, day)["completeness"] == "complete"
    result = client.get("/nutrition/readiness", headers=owner, params={"today": TODAY}).json()
    assert result["complete_intake_days"] == 1
    assert result["usable_intake_days"] == 0
    assert not result["data_ready"]


def test_concurrent_meal_add_and_confirmation_cannot_leave_day_complete(tmp_path):
    from concurrent.futures import ThreadPoolExecutor
    from contextlib import contextmanager
    from threading import Barrier

    from fastapi.testclient import TestClient
    from sqlalchemy import create_engine
    from sqlalchemy.orm import Session

    from app.database import Base, get_db
    from app.main import app

    engine = create_engine(f"sqlite:///{tmp_path / 'stage2.db'}")
    Base.metadata.create_all(engine)

    @contextmanager
    def replacement():
        def db():
            with Session(engine, autoflush=False) as session:
                yield session

        app.dependency_overrides[get_db] = db
        try:
            yield TestClient(app)
        finally:
            app.dependency_overrides.pop(get_db)
            engine.dispose()

    with replacement() as api, ThreadPoolExecutor(max_workers=2) as pool:
        owner = register_and_login(api)
        food_id = add_food(api, owner)
        day = TODAY - timedelta(days=1)
        add_meal(api, owner, food_id, day)
        revision = day_meals(api, owner, day)["meal_revision"]
        barrier = Barrier(2)

        def confirm():
            barrier.wait(timeout=5)
            return mark(api, owner, day, "complete", revision).status_code

        def edit_log():
            barrier.wait(timeout=5)
            return add_meal(api, owner, food_id, day)

        marking = pool.submit(confirm)
        adding = pool.submit(edit_log)
        assert marking.result(timeout=15) in (200, 409)
        assert adding.result(timeout=15) > 0
        assert day_meals(api, owner, day)["completeness"] == "unknown"
