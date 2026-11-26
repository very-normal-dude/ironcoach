import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import main
from app.database import Base, get_db


@pytest.fixture()
def client():
    # Fresh in-memory database for every test, so tests never touch real data.
    engine = create_engine(
        "sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False)
    Base.metadata.create_all(bind=engine)

    # point seeding + requests at the test DB
    main.SessionLocal = TestingSession
    main.seed_exercises()
    main.seed_foods()  # no seed file in tests, and the custom CSV has no values yet: must not crash

    def override_get_db():
        db = TestingSession()
        try:
            yield db
        finally:
            db.close()

    main.app.dependency_overrides[get_db] = override_get_db
    yield TestClient(main.app)
    main.app.dependency_overrides.clear()


def register_and_login(client, email="a@test.com", password="password123"):
    r = client.post("/auth/register", json={"email": email, "password": password})
    assert r.status_code == 201, r.text
    r = client.post("/auth/login", data={"username": email, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_health(client):
    assert client.get("/health").json() == {"status": "ok"}


def test_duplicate_email_rejected(client):
    register_and_login(client)
    r = client.post("/auth/register", json={"email": "a@test.com", "password": "password123"})
    assert r.status_code == 409


def test_wrong_password(client):
    register_and_login(client)
    r = client.post("/auth/login", data={"username": "a@test.com", "password": "wrongwrong"})
    assert r.status_code == 401


def test_protected_route_needs_token(client):
    assert client.get("/workouts").status_code == 401


def test_full_workout_flow(client):
    headers = register_and_login(client)
    bench = client.get("/exercises", params={"q": "Barbell Bench Press"}).json()[0]

    r = client.post(
        "/workouts",
        headers=headers,
        json={"sets": [{"exercise_id": bench["id"], "weight_kg": 80, "reps": 8}]},
    )
    assert r.status_code == 201, r.text
    assert r.json()["sets"][0]["estimated_1rm_kg"] == 101.3  # 80 * (1 + 8/30)

    assert len(client.get("/workouts", headers=headers).json()) == 1

    progress = client.get(f"/exercises/{bench['id']}/progress", headers=headers).json()
    assert len(progress) == 1 and progress[0]["best_estimated_1rm_kg"] == 101.3


def test_unknown_exercise_rejected(client):
    headers = register_and_login(client)
    r = client.post(
        "/workouts",
        headers=headers,
        json={"sets": [{"exercise_id": 9999, "weight_kg": 50, "reps": 5}]},
    )
    assert r.status_code == 404


def test_users_cannot_see_each_others_workouts(client):
    h1 = register_and_login(client, "one@test.com")
    h2 = register_and_login(client, "two@test.com")
    ex = client.get("/exercises").json()[0]
    client.post(
        "/workouts", headers=h1,
        json={"sets": [{"exercise_id": ex["id"], "weight_kg": 60, "reps": 5}]},
    )
    assert client.get("/workouts", headers=h2).json() == []


def test_advice_is_mock_for_now(client):
    headers = register_and_login(client)
    r = client.post("/advice", headers=headers)
    assert r.status_code == 200 and r.json()["is_mock"] is True


def test_1rm_calculator_endpoint(client):
    r = client.get("/tools/1rm", params={"weight_kg": 100, "reps": 10})
    assert r.json()["estimated_1rm_kg"] == 133.3


# ---------- exercise library ----------
def test_library_is_imported_and_searchable(client):
    everything = client.get("/exercises", params={"limit": 200}).json()
    assert len(everything) == 200  # capped by limit; the library is much bigger

    chest = client.get("/exercises", params={"muscle": "chest", "limit": 200}).json()
    assert len(chest) > 20 and all(e["muscle_group"] == "chest" for e in chest)

    barbell = client.get("/exercises", params={"equipment": "barbell", "limit": 200}).json()
    assert len(barbell) > 20 and all(e["equipment"] == "barbell" for e in barbell)

    squats = client.get("/exercises", params={"q": "squat"}).json()
    assert squats and all("squat" in e["name"].lower() for e in squats)


def test_exercise_detail_has_instructions_and_image_urls(client):
    ex = client.get("/exercises", params={"q": "Barbell Bench Press"}).json()[0]
    detail = client.get(f"/exercises/{ex['id']}").json()
    assert detail["instructions"] and detail["primary_muscles"]
    assert detail["image_urls"] and detail["image_urls"][0].startswith("https://")
    assert ex["thumbnail_url"] == detail["image_urls"][0]
    assert "images" not in detail  # internal field is not exposed
    assert client.get("/exercises/999999").status_code == 404


def test_import_is_idempotent(client):
    from sqlalchemy import func, select

    from app import main, models
    from app.services.exercise_import import import_exercises

    with main.SessionLocal() as db:
        before = db.scalar(select(func.count()).select_from(models.Exercise))
        assert import_exercises(db) == 0  # nothing new the second time
        assert db.scalar(select(func.count()).select_from(models.Exercise)) == before


# ---------- PR flag, last session, stats ----------
def log_set(client, headers, exercise_id, weight_kg, reps, day=None):
    body = {"sets": [{"exercise_id": exercise_id, "weight_kg": weight_kg, "reps": reps}]}
    if day:
        body["date"] = day
    r = client.post("/workouts", headers=headers, json=body)
    assert r.status_code == 201, r.text
    return r.json()


def bench_id(client):
    return client.get("/exercises", params={"q": "Barbell Bench Press"}).json()[0]["id"]


def test_pr_flag(client):
    headers = register_and_login(client)
    ex = bench_id(client)
    assert log_set(client, headers, ex, 80, 8)["sets"][0]["is_pr"] is False   # first ever: no PR
    assert log_set(client, headers, ex, 85, 8)["sets"][0]["is_pr"] is True    # beats 101.3
    assert log_set(client, headers, ex, 70, 5)["sets"][0]["is_pr"] is False   # weaker


def test_pr_within_one_workout(client):
    headers = register_and_login(client)
    ex = bench_id(client)
    log_set(client, headers, ex, 80, 8)
    r = client.post(
        "/workouts", headers=headers,
        json={"sets": [
            {"exercise_id": ex, "weight_kg": 85, "reps": 8},   # PR
            {"exercise_id": ex, "weight_kg": 85, "reps": 8},   # same value: not a new PR
            {"exercise_id": ex, "weight_kg": 90, "reps": 8},   # PR again
        ]},
    )
    assert [s["is_pr"] for s in r.json()["sets"]] == [True, False, True]


def test_pr_is_per_user(client):
    h1 = register_and_login(client, "one@test.com")
    h2 = register_and_login(client, "two@test.com")
    ex = bench_id(client)
    log_set(client, h1, ex, 100, 5)
    assert log_set(client, h2, ex, 40, 5)["sets"][0]["is_pr"] is False  # user 2 has no history


def test_last_session_prefill(client):
    headers = register_and_login(client)
    ex = bench_id(client)
    empty = client.get(f"/exercises/{ex}/last-session", headers=headers).json()
    assert empty == {"date": None, "sets": []}

    log_set(client, headers, ex, 60, 10, day="2026-10-01")
    log_set(client, headers, ex, 70, 6, day="2026-10-20")
    last = client.get(f"/exercises/{ex}/last-session", headers=headers).json()
    assert last["date"] == "2026-10-20"
    assert last["sets"] == [{"weight_kg": 70.0, "reps": 6}]
    assert client.get("/exercises/999999/last-session", headers=headers).status_code == 404


def test_activity_per_day(client):
    from datetime import date

    headers = register_and_login(client)
    ex = bench_id(client)
    today = date.today().isoformat()
    log_set(client, headers, ex, 80, 5, day=today)
    log_set(client, headers, ex, 80, 5, day=today)  # second workout, same day
    days = client.get("/stats/activity", headers=headers).json()
    assert days == [{"date": today, "workouts": 2, "sets": 2, "volume_kg": 800.0}]
    assert client.get("/stats/activity").status_code == 401


def test_muscle_volume(client):
    headers = register_and_login(client)
    bench = bench_id(client)
    squat = client.get("/exercises", params={"q": "Barbell Squat"}).json()[0]
    log_set(client, headers, bench, 80, 5)
    log_set(client, headers, bench, 80, 5)
    log_set(client, headers, squat["id"], 100, 5)
    rows = client.get("/stats/muscle-volume", headers=headers).json()
    by_muscle = {r["muscle_group"]: r for r in rows}
    assert by_muscle["chest"] == {"muscle_group": "chest", "sets": 2, "volume_kg": 800.0}
    assert by_muscle[squat["muscle_group"]]["sets"] == 1
    assert rows[0]["muscle_group"] == "chest"  # most trained first


def test_advice_summary_includes_muscle_groups(client):
    headers = register_and_login(client)
    log_set(client, headers, bench_id(client), 80, 5)
    summary = client.post("/advice", headers=headers).json()["summary"]
    assert summary["sets_per_muscle_group"] == {"chest": 1}


# ---------- foods and meals ----------
def add_global_food(name, calories, protein_g, carbs_g, fat_g, name_ar=None):
    from app import main, models

    with main.SessionLocal() as db:
        food = models.Food(
            name=name, name_ar=name_ar, calories=calories, protein_g=protein_g, carbs_g=carbs_g,
            fat_g=fat_g, source="usda_sr_legacy", source_id=f"usda:{name}",
        )
        db.add(food)
        db.commit()
        return food.id


def test_food_search_matches_every_word_in_any_order(client):
    headers = register_and_login(client)
    chicken = add_global_food("Chicken, broilers or fryers, breast, cooked", 165, 31, 0, 3.6)
    rice = add_global_food("Rice, white, cooked", 130, 2.7, 28, 0.3, name_ar="أرز أبيض")

    found = client.get("/foods", params={"q": "chicken breast"}, headers=headers).json()
    assert [f["id"] for f in found] == [chicken]
    assert [f["id"] for f in client.get("/foods", params={"q": "أرز"}, headers=headers).json()] == [rice]
    assert len(client.get("/foods", headers=headers).json()) == 2
    assert client.get("/foods").status_code == 401


def test_user_created_food_is_private(client):
    h1 = register_and_login(client, "one@test.com")
    h2 = register_and_login(client, "two@test.com")
    body = {"name": "Mom's kibbeh", "name_ar": "كبة أمي", "calories": 250, "protein_g": 14, "carbs_g": 20, "fat_g": 12}
    created = client.post("/foods", headers=h1, json=body)
    assert created.status_code == 201 and created.json()["source"] == "user"
    food_id = created.json()["id"]

    assert [f["id"] for f in client.get("/foods", params={"mine": True}, headers=h1).json()] == [food_id]
    assert client.get("/foods", params={"q": "kibbeh"}, headers=h2).json() == []
    assert client.get(f"/foods/{food_id}", headers=h2).status_code == 404
    assert client.post("/meals", headers=h2, json={"food_id": food_id, "quantity_g": 100}).status_code == 404


def test_food_validation(client):
    headers = register_and_login(client)
    impossible = {"name": "Magic", "calories": 100, "protein_g": 60, "carbs_g": 60, "fat_g": 10}
    assert client.post("/foods", headers=headers, json=impossible).status_code == 422
    negative = {"name": "Bad", "calories": -5, "protein_g": 1, "carbs_g": 1, "fat_g": 1}
    assert client.post("/foods", headers=headers, json=negative).status_code == 422


def test_log_meal_and_day_totals(client):
    from datetime import date

    headers = register_and_login(client)
    chicken = add_global_food("Chicken breast", 165, 31, 0, 3.6)
    rice = add_global_food("Rice", 130, 2.7, 28, 0.3)

    r = client.post("/meals", headers=headers,
                    json={"food_id": chicken, "quantity_g": 200, "meal_type": "lunch"})
    assert r.status_code == 201, r.text
    assert r.json()["nutrition"] == {"calories": 330.0, "protein_g": 62.0, "carbs_g": 0.0, "fat_g": 7.2}
    meal_id = r.json()["id"]
    client.post("/meals", headers=headers, json={"food_id": rice, "quantity_g": 100})

    day = client.get("/meals", headers=headers).json()
    assert day["date"] == date.today().isoformat()
    assert day["totals"] == {"calories": 460.0, "protein_g": 64.7, "carbs_g": 28.0, "fat_g": 7.5}
    assert len(day["entries"]) == 2 and day["entries"][0]["food"]["name"] == "Chicken breast"

    empty = client.get("/meals", params={"date": "2020-01-01"}, headers=headers).json()
    assert empty["entries"] == [] and empty["totals"]["calories"] == 0

    assert client.delete(f"/meals/{meal_id}", headers=headers).status_code == 204
    assert len(client.get("/meals", headers=headers).json()["entries"]) == 1


def test_meal_validation_and_ownership(client):
    h1 = register_and_login(client, "one@test.com")
    h2 = register_and_login(client, "two@test.com")
    food = add_global_food("Egg", 143, 12.6, 0.7, 9.5)
    assert client.post("/meals", headers=h1, json={"food_id": food, "quantity_g": 0}).status_code == 422
    assert client.post("/meals", headers=h1, json={"food_id": 9999, "quantity_g": 50}).status_code == 404
    assert client.post("/meals", headers=h1,
                       json={"food_id": food, "quantity_g": 50, "meal_type": "brunch"}).status_code == 422
    meal = client.post("/meals", headers=h1, json={"food_id": food, "quantity_g": 50}).json()
    assert client.delete(f"/meals/{meal['id']}", headers=h2).status_code == 404  # not yours
    assert client.get("/meals", headers=h2).json()["entries"] == []


def test_nutrition_stats_and_advice_summary(client):
    from datetime import date, timedelta

    headers = register_and_login(client)
    chicken = add_global_food("Chicken breast", 165, 31, 0, 3.6)
    rice = add_global_food("Rice", 130, 2.7, 28, 0.3)
    today = date.today()
    yesterday = (today - timedelta(days=1)).isoformat()
    client.post("/meals", headers=headers, json={"food_id": chicken, "quantity_g": 200})
    client.post("/meals", headers=headers, json={"food_id": rice, "quantity_g": 100, "date": yesterday})

    days = client.get("/stats/nutrition", params={"days": 7}, headers=headers).json()
    assert [d["date"] for d in days] == [yesterday, today.isoformat()]
    assert days[0]["calories"] == 130.0 and days[1]["calories"] == 330.0 and days[1]["meals"] == 1

    only_today = client.get("/stats/nutrition", params={"days": 1}, headers=headers).json()
    assert [d["date"] for d in only_today] == [today.isoformat()]

    nutrition = client.post("/advice", headers=headers).json()["summary"]["nutrition"]
    assert nutrition == {"days_with_meals_logged": 2, "avg_daily_calories": 230.0, "avg_daily_protein_g": 32.4}
