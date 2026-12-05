from datetime import datetime, timedelta, timezone

import pytest

from app.services.intelligence.adaptive_energy import closed_window, infer
from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial
from scripts.eval_anes import evaluate, PROFILE
from tests.test_api import client, register_and_login
from tests.test_nutrition_history import add_food, add_meal, mark


def test_scenarios():
    results = {case: value for case, _, value, _ in evaluate()}
    assert results == dict(stable=2257, rising=None, falling=None, water_spike=2167,
                           missing_weights=None, partial_logs=None, large_bias=None, hidden_bias=2077,
                           short_history=None, irregular_duplicates=2257, activity_change=None,
                           contraindicated=None, overlap=2257)


@pytest.mark.parametrize("override", [
    {"age": 17}, {"age": None}, {"pregnant_or_lactating": True},
    {"eating_disorder_risk": True}, {"other_contraindication": True},
    {"other_contraindication": None}, {"weight_kg": 40},
])
def test_safety(override):
    profile = InitialNutritionRequest(**(PROFILE | override))
    result = infer(estimate_initial(profile), datetime.now().date(), profile.weight_kg, True, {}, {})
    assert result.rule_code == "INITIAL_SCREEN_DECLINED"
    assert result.adaptive_maintenance_kcal_per_day is None


def test_api_history_and_isolation(client):
    today = datetime.now(timezone.utc).date()
    body = PROFILE | {"today": today.isoformat(), "activity_stable": True}
    path = "/intelligence/nutrition/adaptive-estimate"
    assert client.post(path, json=body).status_code == 401
    owner = register_and_login(client)
    other = register_and_login(client, email="isolated@example.org")
    start, _ = closed_window(today)
    food = add_food(client, owner)
    for i in range(28):
        day = start + timedelta(days=i)
        assert client.post("/bodyweights", headers=owner, json={"date": str(day), "weight_kg":70}).is_success
        assert client.post("/meals", headers=owner, json={"date": str(day), "quantity_g":2350, "food_id":food}).is_success
        assert mark(client, owner, day, "complete").is_success
    result = client.post(path, headers=owner, json=body)
    assert result.is_success and result.json()["adaptive_maintenance_kcal_per_day"] == 2258
    base = "/intelligence/nutrition/recommendations"
    saved = client.post(base, headers=owner, json={"receipt": result.headers["X-IronCoach-Nutrition-Preview"]}).json()
    assert saved["snapshot"]["kind"] == "adaptive"
    assert saved["snapshot"]["adaptive_kcal"] == 2258
    assert client.post(path, headers=other, json=body).json()["rule_code"] == "WEIGHT_COVERAGE"
    add_meal(client, owner, food, start)
    assert client.post(path, headers=owner, json=body).json()["rule_code"] == "INTAKE_COVERAGE"
    assert client.get(f"{base}/{saved['id']}", headers=owner).json() == saved

@pytest.mark.parametrize(("daily_kcal", "current_weight", "activity", "value", "code"), [
    (1900, 70, True, 2067, "STABLE_WEIGHT_ESTIMATE"),
    (2450, 70, True, 2267, "STABLE_WEIGHT_ESTIMATE"),
    (2167, 74, True, None, "CURRENT_WEIGHT_MISMATCH"),
    (2167, 70, None, None, "ACTIVITY_UNCONFIRMED"),
    (0, 70, True, None, "INTAKE_COVERAGE"),
])
def test_bounds_and_unknowns(daily_kcal, current_weight, activity, value, code):
    today = datetime.now().date()
    start, end = closed_window(today)
    days = [start + timedelta(days=i) for i in range(28)]
    initial = estimate_initial(InitialNutritionRequest(**PROFILE))
    result = infer(initial, today, current_weight, activity,
                   {day: [70] for day in days}, dict.fromkeys(days, daily_kcal))
    assert result.adaptive_maintenance_kcal_per_day == value
    assert result.rule_code == code
    assert closed_window(today + timedelta(days=28))[0] == end + timedelta(days=1)
