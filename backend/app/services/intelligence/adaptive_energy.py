"""Original, deterministic stable-weight maintenance inference."""
from datetime import date, timedelta
from itertools import combinations
from math import isfinite
from statistics import mean, median
from typing import Literal

from pydantic import BaseModel

from app.services.intelligence.nutrition_engine import InitialNutritionResult


class AdaptivePreview(BaseModel):
    rule_version: Literal["0.3.0"] = "0.3.0"
    initial: InitialNutritionResult
    window_start: date
    window_end: date
    rule_code: Literal[
        "INITIAL_SCREEN_DECLINED", "ACTIVITY_UNCONFIRMED", "WEIGHT_COVERAGE",
        "INTAKE_COVERAGE", "WEIGHT_UNSTABLE", "CURRENT_WEIGHT_MISMATCH",
        "INTAKE_INCONSISTENT", "STABLE_WEIGHT_ESTIMATE",
    ]
    uncertainty: Literal["unavailable", "limited"] = "unavailable"
    adaptive_maintenance_kcal_per_day: int | None = None


def closed_window(today):
    epoch = date(1970, 1, 5)
    boundary = today - timedelta(days=(today - epoch).days % 28)
    return boundary - timedelta(days=28), boundary - timedelta(days=1)


def infer(initial, today, current_weight, activity_stable, weights, intake):
    start, end = closed_window(today)
    context = dict(initial=initial, window_start=start, window_end=end)

    def abstain(code):
        return AdaptivePreview(**context, rule_code=code)

    baseline = initial.estimated_maintenance_kcal_per_day
    if baseline is None:
        return abstain("INITIAL_SCREEN_DECLINED")
    if activity_stable is not True:
        return abstain("ACTIVITY_UNCONFIRMED")

    weekly_weights, weekly_intakes, observed = [], [], []
    for week in range(4):
        days = [start + timedelta(days=week * 7 + i) for i in range(7)]
        dated = [(d, median(weights[d])) for d in days if weights.get(d)]
        if len(dated) < 3:
            return abstain("WEIGHT_COVERAGE")
        observed.extend(d for d, _ in dated)
        weekly_weights.append((median(d.toordinal() for d, _ in dated), median(w for _, w in dated)))
        if any(d not in intake or not isfinite(intake[d]) or intake[d] <= 0 for d in days):
            return abstain("INTAKE_COVERAGE")
        weekly_intakes.append(mean(intake[d] for d in days))
    if (observed[-1] - observed[0]).days < 21:
        return abstain("WEIGHT_COVERAGE")
    level = median(w for _, w in weekly_weights)
    if abs(current_weight - weekly_weights[-1][1]) > 0.02 * level:
        return abstain("CURRENT_WEIGHT_MISMATCH")
    # Require the full trend and each leave-one-week-out trend to be stable.
    for sample in [weekly_weights, *combinations(weekly_weights, 3)]:
        slopes = [7 * (w2 - w1) / (d2 - d1) for (d1, w1), (d2, w2) in combinations(sample, 2)]
        if abs(median(slopes)) > 0.0015 * level:
            return abstain("WEIGHT_UNSTABLE")
    center = median(weekly_intakes)
    if abs(center - baseline) > 0.15 * baseline or max(weekly_intakes) - min(weekly_intakes) > 0.15 * center:
        return abstain("INTAKE_INCONSISTENT")
    cap = min(100, 0.05 * baseline)
    estimate = round(baseline + max(-cap, min(cap, 0.5 * (center - baseline))))
    if not 1400 <= estimate <= 4500:
        return abstain("INTAKE_INCONSISTENT")
    return AdaptivePreview(**context, rule_code="STABLE_WEIGHT_ESTIMATE", uncertainty="limited",
                           adaptive_maintenance_kcal_per_day=estimate)
