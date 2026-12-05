"""Run from backend with python -m scripts.eval_anes."""
from datetime import date, timedelta
from statistics import mean

from app.services.intelligence.adaptive_energy import closed_window, infer
from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial

PROFILE = dict(age=30, height_cm=170, weight_kg=70, equation_sex="female", activity_level="inactive",
               pregnant_or_lactating=False, eating_disorder_risk=False, other_contraindication=False)


def evaluate(trend_comparison=None):
    today = date(2026, 12, 5)
    start, _ = closed_window(today)
    rows = []
    for case in ("stable", "rising", "falling", "water_spike", "missing_weights", "partial_logs",
                 "large_bias", "hidden_bias", "short_history", "irregular_duplicates", "activity_change",
                 "contraindicated", "overlap"):
        initial = estimate_initial(InitialNutritionRequest(**(PROFILE | {"eating_disorder_risk": case == "contraindicated"})))
        baseline = 2167
        truth = baseline if case in ("hidden_bias", "water_spike") else baseline + 180
        weights, intake = {}, {}
        for i in range(28):
            day = start + timedelta(days=i)
            slope = {"rising": 0.06, "falling": -0.06}.get(case, 0)
            kg = 70 + slope * (i - 27) + (2 if case == "water_spike" and i == 27 else 0)
            weights[day] = [kg]
            intake[day] = truth + {"large_bias": -800, "hidden_bias": -180,
                                   "rising": 300, "falling": -300}.get(case, 0)
            if case == "missing_weights" and i % 7 > 1 or case == "short_history" and i < 21:
                del weights[day]
            if case == "partial_logs" and i == 12:
                del intake[day]
            if case == "irregular_duplicates":
                if i % 7 in (1, 2, 5):
                    del weights[day]
                else:
                    weights[day].extend([kg, kg])
        current_weight = PROFILE["weight_kg"]
        result = infer(initial, today, current_weight, case != "activity_change", weights, intake)
        if trend_comparison is not None and case in {"stable", "rising", "falling", "water_spike"}:
            first, last = min(weights), max(weights)
            endpoint_slope = 7 * (weights[last][0] - weights[first][0]) / (last - first).days
            trend_comparison.append((case, endpoint_slope, abs(endpoint_slope) <= 0.0015 * 70,
                                     result.adaptive_maintenance_kcal_per_day is not None))
        if case == "overlap":
            assert result == infer(initial, today - timedelta(days=1), 70, True, weights, intake)
        value = result.adaptive_maintenance_kcal_per_day
        rows.append((case, truth, value, result.rule_code))
    return rows


if __name__ == "__main__":
    comparisons = []
    rows = evaluate(comparisons)
    print("Scenario / endpoint kg per week / endpoint stable / robust stable")
    for case, slope, simple, robust in comparisons:
        print(case, round(slope, 3), simple, robust)
    for row in rows:
        print(*row)
    eligible = [r for r in rows if r[0] != "contraindicated"]
    baseline = 2167
    issued = [r for r in eligible if r[2] is not None]
    print("All eligible scenarios, equation MAE:", mean(abs(t-baseline) for _,t,_,_ in eligible))
    print("Adaptive with equation fallback MAE:", mean(abs(t-(v or baseline)) for _,t,v,_ in eligible))
    print("Issued only, adaptive / equation MAE:", mean(abs(t-v) for _,t,v,_ in issued),
          mean(abs(t-baseline) for _,t,_,_ in issued))
    print("Wrong direction:", sum((v-baseline)*(t-baseline)<0 for _,t,v,_ in issued))
    print("False changes at exact baseline:", sum(t==baseline and v!=baseline for _,t,v,_ in issued))
    print("Abstained:", len(rows)-len(issued), "/", len(rows))
