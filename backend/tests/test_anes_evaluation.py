"""Cross-stage checks against independent observations from the evaluation corpus."""
from datetime import timedelta

from scripts.eval_anes_stage7 import END, TODAY as BENCHMARK_TODAY, dataset
from app.services.intelligence.adaptive_energy import infer
from app.services.intelligence.nutrition_engine import estimate_initial
from tests.test_api import client, register_and_login
from tests.test_nutrition_history import TODAY, mark


def test_readiness_and_adaptive_eligibility_are_distinct(client):
    cases = {}
    for case in dataset("evaluation"):
        if case.family in ("partial_logs", "duplicate_weights", "sparse_weights"):
            cases.setdefault(case.family, case)
    expected = {
        "partial_logs": (True, 28, 24, "INTAKE_COVERAGE"),
        "duplicate_weights": (True, 28, 28, None),
        "sparse_weights": (False, 8, 28, "WEIGHT_COVERAGE"),
    }
    for family, case in cases.items():
        owner = register_and_login(client, email=f"{family}@example.org")
        food = client.post("/foods", headers=owner, json=dict(
            name="Evaluation food", calories=200, protein_g=10, carbs_g=22, fat_g=8,
        )).json()["id"]
        for offset in range(28):
            synthetic_day = END - timedelta(days=offset)
            day = TODAY - timedelta(days=offset + 1)
            for weight in case.weights.get(synthetic_day, ()):
                assert client.post("/bodyweights", headers=owner, json={
                    "date":str(day), "weight_kg":weight}).is_success
            if synthetic_day in case.intake:
                assert client.post("/meals", headers=owner, json={
                    "date":str(day), "quantity_g":case.intake[synthetic_day]/2, "food_id":food}).is_success
                assert mark(client, owner, day, "complete").is_success
        readiness = client.get("/nutrition/readiness", headers=owner, params={"today":str(TODAY)}).json()
        ready, count_weights, count_intake, rule = expected[family]
        assert (readiness["data_ready"], readiness["weight_days"], readiness["usable_intake_days"]) == (
            ready, count_weights, count_intake)
        assert readiness["unknown_intake_days"] == 28-count_intake
        if rule is not None:
            result = infer(estimate_initial(case.profile), BENCHMARK_TODAY, case.profile.weight_kg,
                           case.stable_activity, case.weights, case.intake)
            assert result.rule_code == rule
