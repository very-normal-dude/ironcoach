from collections import defaultdict
from datetime import timedelta
from itertools import islice

from app.services.intelligence.adaptive_energy import closed_window, infer
from app.services.intelligence.nutrition_engine import estimate_initial
from scripts.eval_anes import PROFILE
from scripts.eval_anes_stage71 import (
    DEV_FAMILIES, DEV_PROFILES, DEV_SEEDS, EVAL_FAMILIES, EVAL_PROFILES, EVAL_SEEDS,
    dataset, paired, pattern_checks, predict,
)
from tests.test_api import client, register_and_login
from tests.test_nutrition_history import TODAY, mark


def test_holdout_and_fully_crossed_training_design():
    assert set(DEV_PROFILES).isdisjoint(EVAL_PROFILES)
    assert DEV_FAMILIES.keys().isdisjoint(EVAL_FAMILIES)
    assert set(DEV_SEEDS).isdisjoint(EVAL_SEEDS)
    cells = defaultdict(set)
    for trace in dataset("evaluation"):
        if trace.family == "correlated_plateau":
            cells[trace.seed, trace.profile_id, trace.error_band].add(trace.training)
            error = estimate_initial(trace.profile).estimated_maintenance_kcal_per_day - trace.truth
            assert -20 <= error <= 20 if trace.error_band == 0 else error * trace.error_band >= 160
    assert len(cells) == len(EVAL_SEEDS) * len(EVAL_PROFILES) * 3
    assert all(training == {False, True} for training in cells.values())


def test_default_mirror_and_paired_oracle():
    for trace in islice(dataset("development"), 60):
        initial = estimate_initial(trace.profile)
        production = infer(initial, trace.today, trace.profile.weight_kg, trace.activity_stable,
                           trace.weights, trace.intake)
        assert predict(trace,initial.estimated_maintenance_kcal_per_day,"median_robust") == (
            production.adaptive_maintenance_kcal_per_day,production.rule_code)
    rows = [dict(truth=100, equation=120, candidate=105, seed=1, family="first", profile=0),
            dict(truth=100, equation=115, candidate=None, seed=2, family="second", profile=1)]
    contrast = paired(rows,[(1,"candidate"),(-1,"equation")])
    assert contrast["delta_mae"] == -7.5
    assert contrast["groups"]["seed"]["group_means"] == {1:-15, 2:0}
    assert contrast["groups"]["seed"]["resampling_95"] == [-15,0]


def test_nutrient_patterns_match_prespecified_cases():
    scenarios = pattern_checks()
    assert len(scenarios) == 21
    for nutrient in ("protein_g","carbs_g","fat_g"):
        assert scenarios[f"{nutrient}:below"]["pattern"] == "below"
        assert scenarios[f"{nutrient}:within"]["pattern"] == "within"
        assert scenarios[f"{nutrient}:above"]["pattern"] == "above"


def test_readiness_and_adaptation_use_same_persisted_evidence(client):
    owner = register_and_login(client)
    food = client.post("/foods", headers=owner, json=dict(
        name="Synthetic food", calories=200, protein_g=10, carbs_g=22, fat_g=8,
    )).json()["id"]
    start, end = closed_window(TODAY)
    missing = end
    for offset in range((TODAY-start).days):
        day = start + timedelta(days=offset)
        assert client.post("/bodyweights",headers=owner,json={"date":str(day),"weight_kg":70}).is_success
        assert client.post("/meals",headers=owner,json={"date":str(day),"food_id":food,
                                                       "quantity_g":1080}).is_success
        if day != missing:
            assert mark(client,owner,day,"complete").is_success
    query = {"today":str(TODAY)}
    payload = PROFILE | query | {"activity_stable":True}
    endpoint = "/intelligence/nutrition/adaptive-estimate"
    assert client.get("/nutrition/readiness",headers=owner,params=query).json()["data_ready"]
    assert client.post(endpoint,headers=owner,json=payload).json()["rule_code"] == "INTAKE_COVERAGE"
    assert mark(client,owner,missing,"complete").is_success
    assert client.post(endpoint,headers=owner,json=payload).json()["rule_code"] == "STABLE_WEIGHT_ESTIMATE"
