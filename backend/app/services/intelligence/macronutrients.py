"""Maintenance-based adult macronutrient preview. All quantities are per day."""
from datetime import date, timedelta
from math import ceil, floor, isfinite
from statistics import median
from typing import Literal

from pydantic import BaseModel

from app.services.intelligence.adaptive_energy import AdaptivePreview


Goal = Literal["maintain", "gain_strength", "build_muscle", "lose_fat"]
Macro = Literal["protein_g", "carbs_g", "fat_g"]
MACROS = ("protein_g", "carbs_g", "fat_g")


class GramRange(BaseModel):
    low: float
    high: float
    example: float


class IntakeComparison(BaseModel):
    median_g: float
    pattern: Literal["below", "above", "within", "mixed", "insufficient"]


class Balance(BaseModel):
    start: date
    end: date
    confirmed_days: int
    usable_days: int
    rule_code: Literal["HISTORY_SPARSE", "LABEL_ENERGY_MISMATCH", "INTAKE_REVIEW", "HISTORY_ASSESSED"]
    nutrients: dict[Macro, IntakeComparison]


class MacroPreview(BaseModel):
    rule_version: Literal["0.4.0"] = "0.4.0"
    maintenance: AdaptivePreview
    rule_code: Literal["SCREEN_DECLINED", "CONTEXT_REQUIRED", "NO_FEASIBLE_SPLIT",
                       "ADULT_RANGE", "TRAINING_RANGE", "STRENGTH_GOAL_RANGE"]
    source: Literal["adaptive", "initial"] | None = None
    energy_kcal: int | None = None
    uncertainty: Literal["limited", "unavailable"] = "unavailable"
    ranges: dict[Macro, GramRange] | None = None
    balance: Balance | None = None


def feasible_ranges(energy, weight, protein_low, protein_high):
    """Project feasible energy-matched menus onto each nutrient axis."""
    min_p = ceil(max(weight * protein_low, energy * 0.10 / 4))
    max_p = floor(min(weight * protein_high, energy * 0.35 / 4))
    min_c = max(130, energy * 0.45 / 4)
    max_c = energy * 0.65 / 4
    endpoints = []
    for protein in range(min_p, max_p + 1):
        remaining = energy - 4 * protein
        low_f = ceil(max(energy * 0.20, remaining - 4 * max_c) / 9)
        high_f = floor(min(energy * 0.35, remaining - 4 * min_c) / 9)
        if low_f <= high_f:
            for fat in (low_f, high_f):
                endpoints.append((protein, (remaining - 9 * fat) / 4, fat))
    if not endpoints:
        return None
    # The midpoint of two feasible menus also satisfies all linear constraints.
    first, last = endpoints[0], endpoints[-1]
    return {name: GramRange(low=min(row[i] for row in endpoints),
                            high=max(row[i] for row in endpoints),
                            example=(first[i] + last[i]) / 2)
            for i, name in enumerate(MACROS)}


def assess_balance(today, days, ranges, maintenance_kcal):
    start = today - timedelta(days=14)
    confirmed = {d: totals for d, totals in days.items() if start <= d < today}
    weeks = [[], []]
    quality_code = None
    for day, totals in confirmed.items():
        energy = totals["calories"]
        if not all(isfinite(totals[k]) and totals[k] >= 0 for k in (*MACROS, "calories")):
            quality_code = "LABEL_ENERGY_MISMATCH"
            continue
        implied = 4 * (totals["protein_g"] + totals["carbs_g"]) + 9 * totals["fat_g"]
        if energy <= 0 or abs(implied - energy) > 0.20 * energy:
            quality_code = "LABEL_ENERGY_MISMATCH"
            continue
        if not 0.5 * maintenance_kcal <= energy <= 2 * maintenance_kcal:
            quality_code = quality_code or "INTAKE_REVIEW"
            continue
        weeks[(day - start).days // 7].append(totals)
    usable = weeks[0] + weeks[1]
    code = "HISTORY_ASSESSED"
    if quality_code:
        code = quality_code
    elif min(map(len, weeks)) < 5:
        code = "HISTORY_SPARSE"
    nutrients = {}
    for key in MACROS:
        if not usable:
            break
        pattern = "insufficient"
        if code == "HISTORY_ASSESSED":
            pattern = "mixed"
            for label, check in (
                ("below", lambda x: x < ranges[key].low),
                ("above", lambda x: x > ranges[key].high),
                ("within", lambda x: ranges[key].low <= x <= ranges[key].high),
            ):
                if all(sum(check(row[key]) for row in week) >= 0.75 * len(week) for week in weeks):
                    pattern = label
                    break
        nutrients[key] = IntakeComparison(median_g=round(median(r[key] for r in usable), 1),
                                           pattern=pattern)
    return Balance(start=start, end=today - timedelta(days=1), confirmed_days=len(confirmed),
                   usable_days=len(usable), rule_code=code, nutrients=nutrients)


def recommend(maintenance, today, weight, goal, resistance_training, days):
    initial = maintenance.initial.estimated_maintenance_kcal_per_day
    if initial is None:
        return MacroPreview(maintenance=maintenance, rule_code="SCREEN_DECLINED")
    if goal is None or resistance_training is None:
        return MacroPreview(maintenance=maintenance, rule_code="CONTEXT_REQUIRED")
    adaptive = maintenance.adaptive_maintenance_kcal_per_day
    energy = adaptive or initial
    low, high, code = 0.8, 1.6, "ADULT_RANGE"
    if resistance_training:
        low, high, code = 1.4, 2.0, "TRAINING_RANGE"
        if goal in ("build_muscle", "gain_strength"):
            low, code = 1.6, "STRENGTH_GOAL_RANGE"
    ranges = feasible_ranges(energy, weight, low, high)
    if ranges is None:
        return MacroPreview(maintenance=maintenance, rule_code="NO_FEASIBLE_SPLIT")
    return MacroPreview(maintenance=maintenance, rule_code=code, uncertainty="limited",
                        source="adaptive" if adaptive is not None else "initial", energy_kcal=energy,
                        ranges=ranges, balance=assess_balance(today, days, ranges, energy))
