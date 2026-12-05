from datetime import timedelta

import pytest

from app.services.intelligence.adaptive_energy import infer
from app.services.intelligence.macronutrients import assess_balance, feasible_ranges, recommend
from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial
from scripts.eval_anes import PROFILE
from tests.test_api import client, register_and_login
from tests.test_nutrition_history import TODAY, add_meal, mark

PATH = "/intelligence/nutrition/macronutrients"


def maintenance(**overrides):
    initial = estimate_initial(InitialNutritionRequest(**(PROFILE | overrides)))
    return infer(initial, TODAY, PROFILE["weight_kg"], False, {}, {})


@pytest.mark.parametrize(("training", "goal", "code", "minimum"), [
    (True, "gain_strength", "STRENGTH_GOAL_RANGE", 112),
    (True, "maintain", "TRAINING_RANGE", 98),
    (False, "lose_fat", "ADULT_RANGE", 56),
])
def test_energy_matched_ranges(training, goal, code, minimum):
    result = recommend(maintenance(), TODAY, 70, goal, training, {})
    assert result.source == "initial" and result.energy_kcal == 2167 and result.rule_code == code
    p, c, f = (result.ranges[k] for k in ("protein_g", "carbs_g", "fat_g"))
    assert p.low == minimum
    for r, factor, low, high in [(p, 4, .10, .35), (c, 4, .45, .65), (f, 9, .20, .35)]:
        assert r.low <= r.example <= r.high
        assert low <= r.low * factor / 2167 <= r.high * factor / 2167 <= high
    assert 4 * (p.example + c.example) + 9 * f.example == result.energy_kcal
    assert result.balance.nutrients == {}


def test_adaptive_preference_and_incompatible_constraints():
    adaptive = maintenance().model_copy(update={"adaptive_maintenance_kcal_per_day": 2257,
                                              "rule_code": "STABLE_WEIGHT_ESTIMATE", "uncertainty": "limited"})
    result = recommend(adaptive, TODAY, 70, "maintain", False, {})
    assert (result.source, result.energy_kcal) == ("adaptive", 2257)
    assert feasible_ranges(1400, 350, 1.6, 2.0) is None
    assert recommend(adaptive, TODAY, 350, "build_muscle", True, {}).rule_code == "NO_FEASIBLE_SPLIT"


@pytest.mark.parametrize("overrides", [{"age": 18}, {"age": None}, {"eating_disorder_risk": True},
    {"pregnant_or_lactating": True}, {"other_contraindication": True}, {"other_contraindication": None},
    {"weight_kg": 25}, {"height_cm": None}, {"activity_level": None}])
def test_no_screened_out_recommendations(overrides):
    result = recommend(maintenance(**overrides), TODAY, 70, "maintain", True, {})
    assert result.rule_code == "SCREEN_DECLINED"
    assert result.ranges is result.balance is result.energy_kcal is None


def test_pattern_requires_repeated_evidence_in_both_weeks():
    ranges = feasible_ranges(2167, 70, 1.6, 2.0)
    day = dict(calories=2160, protein_g=90, carbs_g=270, fat_g=80)
    days = {TODAY - timedelta(days=i): day for i in [1, 2, 3, 4, 5, 8, 9, 10, 11, 12]}
    balance = assess_balance(TODAY, days, ranges, 2167)
    assert balance.rule_code == "HISTORY_ASSESSED"
    assert balance.nutrients["protein_g"].pattern == "below"
    assert balance.nutrients["carbs_g"].pattern == "within"
    assert balance.nutrients["fat_g"].pattern == "within"
    for i in [1, 2]:
        days[TODAY - timedelta(days=i)] = day | {"protein_g": 130, "calories": 2320}
    assert assess_balance(TODAY, days, ranges, 2167).nutrients["protein_g"].pattern == "mixed"
    days.pop(TODAY - timedelta(days=5))
    assert assess_balance(TODAY, days, ranges, 2167).rule_code == "HISTORY_SPARSE"
    days[TODAY - timedelta(days=5)] = day | {"calories": 100}
    quality = assess_balance(TODAY, days, ranges, 2167)
    assert (quality.rule_code, quality.usable_days, quality.confirmed_days) == ("LABEL_ENERGY_MISMATCH", 9, 10)
    assert quality.nutrients["protein_g"].pattern == "insufficient"
    days[TODAY - timedelta(days=5)] = dict(calories=80, protein_g=10, carbs_g=10, fat_g=0)
    assert assess_balance(TODAY, days, ranges, 2167).rule_code == "INTAKE_REVIEW"


def test_api_isolation_completeness_and_validation(client):
    body = PROFILE | {"today": str(TODAY), "activity_stable": True, "goal": "maintain",
                      "resistance_training": False}
    assert client.post(PATH, json=body).status_code == 401
    owner = register_and_login(client)
    other = register_and_login(client, email="macro-other@example.org")
    food = client.post("/foods", headers=owner, json=dict(name="Macro fixture", calories=200,
        protein_g=10, carbs_g=22, fat_g=8)).json()["id"]
    dates = [TODAY - timedelta(days=i) for i in (1, 2, 3)]
    for d in dates:
        assert client.post("/meals", headers=owner, json={
            "food_id": food, "date": str(d), "quantity_g": 1000}).is_success
    assert mark(client, owner, dates[0], "complete").is_success
    assert mark(client, owner, dates[1], "incomplete").is_success
    response = client.post(PATH, headers=owner, json=body)
    assert response.headers["cache-control"] == "no-store"
    balance = response.json()["balance"]
    assert balance["usable_days"] == balance["confirmed_days"] == 1
    assert balance["nutrients"]["protein_g"]["median_g"] == 100
    assert client.post(PATH, headers=other, json=body).json()["balance"]["nutrients"] == {}
    add_meal(client, owner, food, dates[0])
    assert client.post(PATH, headers=owner, json=body).json()["balance"]["usable_days"] == 0
    for override in [{"resistance_training": None}, {"goal": None}]:
        assert client.post(PATH, headers=owner, json=body | override).json()["rule_code"] == "CONTEXT_REQUIRED"
    for override in [{"goal": "fast_cut"}, {"resistance_training": "yes"}, {"weight_kg": 700},
                     {"energy_kcal": 300}, {"today": str(TODAY + timedelta(days=5))}]:
        assert client.post(PATH, headers=owner, json=body | override).status_code == 422


def test_energy_grid():
    for energy in (1400, 1599, 2167, 3000, 4500):
        for weight in (25, 45, 70, 120, 225, 350):
            for low, high in [(0.8, 1.6), (1.4, 2.0), (1.6, 2.0)]:
                ranges = feasible_ranges(energy, weight, low, high)
                if ranges is None:
                    continue
                p, c, f = (ranges[k] for k in ("protein_g", "carbs_g", "fat_g"))
                assert low * weight <= p.low <= p.high <= high * weight
                assert p.low >= 0.1 * energy / 4 and p.high <= 0.35 * energy / 4
                assert c.low >= max(130, 0.45 * energy / 4) and c.high <= 0.65 * energy / 4
                assert f.low >= 0.2 * energy / 9 and f.high <= 0.35 * energy / 9
                assert 4 * (p.example + c.example) + 9 * f.example == energy


def test_api_prefers_real_adaptive_history(client):
    from app.services.intelligence.adaptive_energy import closed_window

    owner = register_and_login(client)
    food = client.post("/foods", headers=owner, json=dict(name="Training fixture", calories=235,
        protein_g=12, carbs_g=31, fat_g=7)).json()["id"]
    start, _ = closed_window(TODAY)
    for offset in range(28):
        day = start + timedelta(days=offset)
        if offset % 7 in (0, 3, 6):
            assert client.post("/bodyweights", headers=owner, json={"date": str(day), "weight_kg": 70}).is_success
        assert client.post("/meals", headers=owner, json={"date": str(day), "food_id": food, "quantity_g": 1000}).is_success
        assert mark(client, owner, day, "complete").is_success
    profile_before = client.get("/auth/me", headers=owner).json()
    body = PROFILE | {"today": str(TODAY), "activity_stable": True, "goal": "build_muscle",
                      "resistance_training": True}
    result = client.post(PATH, headers=owner, json=body).json()
    assert result["rule_code"] == "STRENGTH_GOAL_RANGE"
    assert result["source"] == "adaptive" and result["energy_kcal"] == 2258
    assert result["maintenance"]["initial"]["estimated_maintenance_kcal_per_day"] == 2167
    assert client.get("/auth/me", headers=owner).json() == profile_before
