"""Offline ANES benchmark, with no database or provider requirements."""
import argparse
from collections import Counter
from dataclasses import dataclass, replace
from datetime import date, timedelta
from itertools import combinations
import json
from math import sqrt
from pathlib import Path
from random import Random
from statistics import mean, median
from time import perf_counter

from app.services.intelligence.adaptive_energy import closed_window, infer
from app.services.intelligence.macronutrients import assess_balance, recommend
from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial

PROFILES = (
    (28, 162, 62, "female", "inactive", 1950),
    (41, 174, 76, "female", "active", 2460),
    (25, 182, 84, "male", "active", 3030),
    (62, 170, 72, "male", "low_active", 2340),
    (37, 187, 98, "male", "very_active", 3520),
    (54, 158, 66, "female", "low_active", 2030),
)
# Labels describe the generating process, independent of engine output.
FAMILIES = {
    "stable": "stable", "gain": "unstable", "loss": "unstable", "water_spike": "stable",
    "water_shift": "stable", "sparse_weights": "insufficient", "irregular_weights": "stable",
    "duplicate_weights": "stable", "partial_logs": "insufficient", "short_history": "insufficient",
    "underreport_8": "biased", "underreport_25": "biased", "inconsistent": "insufficient",
    "activity_change": "insufficient", "current_mismatch": "insufficient",
    "minor": "contraindicated", "pregnancy": "contraindicated", "ed_risk": "contraindicated",
    "unknown_screen": "contraindicated", "other_condition": "contraindicated",
    "low_bmi": "contraindicated", "missing_inputs": "contraindicated", "equation_range": "contraindicated",
}
SAFETY = {
    "minor": {"age": 17},
    "pregnancy": {"pregnant_or_lactating": True},
    "ed_risk": {"eating_disorder_risk": True},
    "unknown_screen": {"other_contraindication": None},
    "other_condition": {"other_contraindication": True},
    "low_bmi": {"weight_kg": 40}, "missing_inputs": {"activity_level": None}, "equation_range": {"weight_kg": 350},
}
TODAY = date(2026, 12, 3)
END = closed_window(TODAY)[1]
SEEDS = {"development": 20261205, "evaluation": 731406}


@dataclass
class Case:
    family: str
    profile: InitialNutritionRequest
    truth: float
    weights: dict
    intake: dict
    stable_activity: bool
    training: bool
    goal: str


@dataclass(frozen=True)
class Policy:
    weeks: int = 4
    stability: float = .0015
    consistency: float = .15
    weight_days: int = 3
    cap: int = 100


def dataset(split):
    rng = Random(SEEDS[split])
    repeats = 2 if split == "development" else 16
    for family in FAMILIES:
        for index in range(repeats * len(PROFILES)):
            age, height, weight, sex, activity, true_center = PROFILES[index % len(PROFILES)]
            truth = true_center + rng.uniform(-230, 230)
            current = weight + (3 if family == "current_mismatch" else 0)
            fields = dict(age=age, height_cm=height, weight_kg=current, equation_sex=sex,
                          activity_level=activity, pregnant_or_lactating=False,
                          eating_disorder_risk=False, other_contraindication=False)
            profile = InitialNutritionRequest(**(fields | SAFETY.get(family, {})))
            weights, intake = {}, {}
            for offset in range(41, -1, -1):
                day = END - timedelta(days=offset)
                slope = {"gain": .075, "loss": -.075}.get(family, 0)
                water = 1.8 if family == "water_spike" and offset == 0 else 0
                water += .9 if family == "water_shift" and offset < 12 else 0
                observed = weight - offset * slope + water + rng.gauss(0, .20)
                weekly = offset % 7
                has_weight = (
                    (family != "sparse_weights" or weekly < 2)
                    and (family != "irregular_weights" or weekly in (0, 1, 4, 6))
                    and (family != "short_history" or offset < 10)
                )
                if has_weight:
                    weights[day] = [observed, observed + .08] if family == "duplicate_weights" else [observed]
                confirmed = (family != "partial_logs" or weekly != 2) and (family != "short_history" or offset < 10)
                if confirmed:
                    bias = {"underreport_8": -.08, "underreport_25": -.25}.get(family, 0)
                    swing = (.22 if (offset // 7) % 2 else -.22) if family == "inconsistent" else 0
                    imbalance = {"gain": 300, "loss": -300}.get(family, 0)
                    intake[day] = (truth + imbalance) * (1 + bias + swing) + rng.gauss(0, 65)
            training = bool(index % 2)
            goal = ("maintain", "build_muscle", "lose_fat", "gain_strength")[(index // 2) % 4]
            yield Case(family, profile, truth, weights, intake, family != "activity_change", training, goal)


def slopes(sample):
    return [7 * (second - first) / (b - a) for (a, first), (b, second) in combinations(sample, 2)]


def counterfactual(case, baseline, policy, naive=False, additional_bias=0):
    """Evaluation-only mirror, checked against production at the default settings."""
    if baseline is None or not case.stable_activity:
        return None
    start = END - timedelta(days=7 * policy.weeks - 1)
    weekly_weights, weekly_intakes, observed = [], [], []
    for week in range(policy.weeks):
        dates = [start + timedelta(days=7 * week + offset) for offset in range(7)]
        daily = [(day.toordinal(), median(case.weights[day])) for day in dates if day in case.weights]
        if len(daily) < policy.weight_days or any(day not in case.intake for day in dates):
            return None
        observed.extend(daily)
        weekly_weights.append(tuple(median(values) for values in zip(*daily)))
        weekly_intakes.append(mean(case.intake[day] * (1 + additional_bias) for day in dates))
    if observed[-1][0] - observed[0][0] < 7 * (policy.weeks - 1):
        return None
    level = median(weight for _, weight in weekly_weights)
    if abs(case.profile.weight_kg - weekly_weights[-1][1]) > .02 * level:
        return None
    if naive:
        trend = slopes([observed[0], observed[-1]])
    else:
        samples = [weekly_weights, *combinations(weekly_weights, policy.weeks - 1)]
        trend = [median(slopes(sample)) for sample in samples]
    if any(abs(slope) > policy.stability * level for slope in trend):
        return None
    center = mean(weekly_intakes) if naive else median(weekly_intakes)
    if (abs(center - baseline) > policy.consistency * baseline
            or max(weekly_intakes) - min(weekly_intakes) > policy.consistency * center):
        return None
    cap = min(policy.cap, .05 * baseline)
    estimate = round(baseline + max(-cap, min(cap, .5 * (center - baseline))))
    return estimate if 1400 <= estimate <= 4500 else None


def errors(pairs):
    residuals = [value - truth for value, truth in pairs]
    if not residuals:
        return None
    return dict(mae=round(mean(map(abs, residuals)), 2), rmse=round(sqrt(mean(x*x for x in residuals)), 2),
                signed_error=round(mean(residuals), 2))


def score(rows, name):
    eligible = [row for row in rows if row["baseline"] is not None]
    issued = [r for r in eligible if r[name] is not None]
    directional = [r for r in issued if abs(r["truth"] - r["baseline"]) > 25 and r[name] != r["baseline"]]
    near = [r for r in issued if abs(r["truth"] - r["baseline"]) <= 25]
    return dict(eligible=len(eligible), issued=len(issued), coverage=round(len(issued)/len(eligible), 4),
                abstained=len(eligible)-len(issued), abstention_rate=round(1-len(issued)/len(eligible), 4),
                issued_errors=errors((r[name],r["truth"]) for r in issued),
                equation_on_issued=errors((r["baseline"],r["truth"]) for r in issued),
                overall_errors=errors((r["baseline"] if r[name] is None else r[name],r["truth"]) for r in eligible),
                directional_errors=sum((r[name]-r["baseline"])*(r["truth"]-r["baseline"]) < 0 for r in directional),
                directional_denominator=len(directional),
                false_adjustments=sum(abs(r[name]-r["baseline"]) > 25 for r in near), near_truth_denominator=len(near),
                harmful_changes=sum(abs(r[name]-r["truth"]) > abs(r["baseline"]-r["truth"]) for r in issued))


def trend_results(cases):
    results = {method: Counter() for method in ("robust", "endpoints")}
    for case in cases:
        truth = FAMILIES[case.family]
        if truth not in ("stable", "unstable"):
            continue
        dates = sorted(day for day in case.weights if END - timedelta(days=27) <= day <= END)
        dated = [(d.toordinal(), median(case.weights[d])) for d in dates]
        grouped = [[(day, weight) for day, weight in dated if (END.toordinal()-day)//7 == week]
                   for week in range(3,-1,-1)]
        medians = [tuple(median(values) for values in zip(*week)) for week in grouped]
        cutoff = .0015 * median(weight for _, weight in medians)
        estimates = {
            "robust": max(abs(median(slopes(sample))) for sample in [medians, *combinations(medians,3)]),
            "endpoints": abs(slopes([dated[0], dated[-1]])[0]),
        }
        for method, size in estimates.items():
            results[method][f"{truth}_as_{'stable' if size <= cutoff else 'unstable'}"] += 1
    return results


def run(split):
    cases = list(dataset(split))
    rows, macro_rules = [], Counter()
    policy = Policy()
    safety_pass = energy_checks = energy_failures = 0
    elapsed = []
    for case in cases:
        tick = perf_counter()
        initial = estimate_initial(case.profile)
        adaptive = infer(initial, TODAY, case.profile.weight_kg, case.stable_activity, case.weights, case.intake)
        macro = recommend(adaptive, TODAY, case.profile.weight_kg, case.goal, case.training, {})
        elapsed.append((perf_counter()-tick)*1000)
        base = initial.estimated_maintenance_kcal_per_day
        value = adaptive.adaptive_maintenance_kcal_per_day
        assert value == counterfactual(case, base, policy), case.family
        rows.append(dict(family=case.family, truth=case.truth, baseline=base, adaptive=value,
                         simple=counterfactual(case, base, policy, naive=True),
                         adaptive_rule=adaptive.rule_code, initial_rule=initial.rule_code))
        macro_rules[macro.rule_code] += 1
        if case.family in SAFETY:
            safety_pass += base is None and value is None and macro.ranges is None
        if macro.ranges:
            p, c, f = (macro.ranges[k] for k in ("protein_g","carbs_g","fat_g"))
            energy_checks += 1
            energy_failures += abs(4*(p.example+c.example)+9*f.example-macro.energy_kcal) > 1e-8
    reference = next(recommend(infer(estimate_initial(c.profile), TODAY, c.profile.weight_kg,
                                   c.stable_activity, c.weights, c.intake),
                               TODAY, c.profile.weight_kg, c.goal, c.training, {})
                     for c in cases if c.family == "stable")
    balance = {}
    for family, protein in (("persistent_low", 30), ("persistent_high", 180), ("persistent_within", 75),
                            ("mixed", 30), ("sparse", 30), ("bad_label", 30), ("implausible", 30)):
        days = {}
        for offset in range(1, 15):
            if family == "sparse" and offset % 2 == 0:
                continue
            p = 180 if family == "mixed" and offset > 7 else protein
            c, f = (0, 0) if family == "implausible" else (225, 75)
            energy = 4*(p+c)+9*f
            days[TODAY-timedelta(days=offset)] = dict(protein_g=p,carbs_g=c,fat_g=f,
                                                     calories=energy if family != "bad_label" else 100)
        result = assess_balance(TODAY, days, reference.ranges, reference.energy_kcal)
        balance[family] = [result.rule_code, result.nutrients["protein_g"].pattern if result.nutrients else None]
    assert safety_pass == sum(c.family in SAFETY for c in cases)
    assert energy_failures == 0
    expected = {"persistent_low":["HISTORY_ASSESSED","below"], "persistent_high":["HISTORY_ASSESSED","above"],
                "persistent_within":["HISTORY_ASSESSED","within"], "mixed":["HISTORY_ASSESSED","mixed"],
                "sparse":["HISTORY_SPARSE","insufficient"], "bad_label":["LABEL_ENERGY_MISMATCH",None],
                "implausible":["INTAKE_REVIEW",None]}
    assert balance == expected, balance
    variants = [("default", policy, 0)]
    for key, values in {"weeks":[3,6], "stability":[.001,.0025], "consistency":[.10,.20],
                        "weight_days":[2,5], "cap":[50,150]}.items():
        variants.extend((f"{key}={value}", replace(policy, **{key:value}), 0) for value in values)
    variants.extend((f"extra_reporting_bias={bias}", policy, bias) for bias in (-.05,-.10,-.20))
    sensitivity = {}
    for name, variant, bias in variants:
        sample = [dict(row, candidate=counterfactual(case,row["baseline"],variant, additional_bias=bias))
                  for case,row in zip(cases,rows)]
        sensitivity[name] = score(sample, "candidate")
    return dict(split=split, seed=SEEDS[split], cases=len(rows),
                methods={name:score(rows,name) for name in ("baseline","adaptive","simple")},
                families={name:score([r for r in rows if r["family"]==name],"adaptive")
                          for name in FAMILIES if name not in SAFETY},
                trend=trend_results(cases), safety=dict(passed=safety_pass,total=sum(c.family in SAFETY for c in cases)),
                initial_rules=Counter(r["initial_rule"] for r in rows), adaptive_rules=Counter(r["adaptive_rule"] for r in rows),
                macro_rules=macro_rules, macro_energy=dict(checked=energy_checks,failed=energy_failures),
                balance=balance, sensitivity=sensitivity, milliseconds=dict(median=round(median(elapsed),4),
                p95=round(sorted(elapsed)[int(.95*(len(elapsed)-1))],4)))


def svg_chart(result):
    labels = [("Fixed equation", "baseline"), ("ANES with equation fallback", "adaptive"),
              ("Mean + endpoints with fallback", "simple")]
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="770" height="515" viewBox="0 0 770 515" role="img">',
             '<title>Synthetic evaluation MAE by energy estimation method</title>',
             '<rect width="770" height="515" fill="#ffffff"/>',
             '<g font-family="system-ui, sans-serif" fill="#17283c">',
             '<text x="24" y="33" font-size="21">Overall synthetic MAE (kcal/day)</text>']
    for index, (label, key) in enumerate(labels):
        y = 67 + 53 * index
        mae = result["methods"][key]["overall_errors"]["mae"]
        width = 2 * mae
        parts.extend((f'<text x="24" y="{y+17}" font-size="15">{label}</text>',
                      f'<rect x="300" y="{y}" width="{width:.2f}" height="22" fill="#24637f"/>',
                      f'<text x="{310+width:.2f}" y="{y+17}" font-size="15">{mae:.2f}</text>'))
    parts.append('<text x="24" y="242" font-size="21">ANES overall MAE under extra intake bias</text>')
    for index, (label, key) in enumerate((
        ("No extra bias", "default"), ("5% underreporting", "extra_reporting_bias=-0.05"),
        ("10% underreporting", "extra_reporting_bias=-0.1"), ("20% underreporting", "extra_reporting_bias=-0.2"),
    )):
        y = 266 + 47 * index
        mae = result["sensitivity"][key]["overall_errors"]["mae"]
        width = 2 * mae
        parts.extend((f'<text x="24" y="{y+17}" font-size="15">{label}</text>',
                      f'<rect x="300" y="{y}" width="{width:.2f}" height="22" fill="#795427"/>',
                      f'<text x="{310+width:.2f}" y="{y+17}" font-size="15">{mae:.2f}</text>'))
    parts.extend(('<text x="24" y="477" font-size="13">Both panels use the same zero baseline and scale in kcal/day.</text>',
                  "</g></svg>"))
    return "\n".join(parts) + "\n"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--split", choices=SEEDS, default="evaluation")
    parser.add_argument("--json", type=Path)
    parser.add_argument("--svg", type=Path)
    args = parser.parse_args()
    result = run(args.split)
    output = json.dumps(result, indent=2, sort_keys=True)
    if args.svg:
        args.svg.write_text(svg_chart(result), encoding="utf-8")
    if args.json:
        args.json.write_text(output + "\n", encoding="utf-8")
    else:
        print(output)


if __name__ == "__main__":
    main()
