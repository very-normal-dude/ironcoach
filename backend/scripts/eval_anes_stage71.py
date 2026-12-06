"""Stage 7.1 offline factorial evaluation. Production modules are read-only."""
import argparse
from collections import Counter, defaultdict
from dataclasses import dataclass, replace
from datetime import date, timedelta
from html import escape
from itertools import combinations
import json
from math import exp, isfinite, sin, sqrt
from pathlib import Path
from random import Random
from statistics import mean, median
from time import perf_counter

from app.services.intelligence.adaptive_energy import closed_window, infer
from app.services.intelligence.macronutrients import assess_balance, recommend
from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial

DEV_PROFILES = ((28, 162, 62, "female", "inactive"), (41, 174, 76, "female", "active"),
                (25, 182, 84, "male", "active"), (62, 170, 72, "male", "low_active"))
EVAL_PROFILES = ((21, 156, 56, "female", "low_active"), (34, 178, 79, "female", "inactive"),
                 (46, 167, 69, "female", "active"), (68, 160, 63, "female", "very_active"),
                 (19, 173, 65, "male", "inactive"), (33, 190, 96, "male", "very_active"),
                 (52, 177, 82, "male", "active"), (71, 165, 68, "male", "low_active"))
DEV_SEEDS = (20261205, 51103)
EVAL_SEEDS = (731406, 815912, 619929, 446377, 293801)
DEV_FAMILIES = {"iid_flat": False, "linear_drift": True, "single_spike": False}
EVAL_FAMILIES = {
    "correlated_plateau": False, "periodic_hydration": False, "sustained_water_shift": False,
    "accelerating_gain": True, "saturating_loss": True, "scale_replacement": False,
    "selective_underreporting": False, "alternating_meal_bias": False,
    "weekend_gaps": False, "irregular_duplicates": False, "late_start": False,
    "activity_transition": True, "current_disagreement": False,
}
SCREENS = {
    "minor": {"age": 17}, "lactation": {"pregnant_or_lactating": True},
    "disordered_eating": {"eating_disorder_risk": True},
    "unanswered": {"other_contraindication": None},
    "therapeutic_diet": {"other_contraindication": True},
    "invalid_context": {"activity_level": None}, "low_bmi": {"weight_kg": 37},
    "equation_range": {"weight_kg": 350},
}
METHODS = {"median_robust": ("median", "robust"), "mean_robust": ("mean", "robust"),
           "median_endpoint": ("median", "endpoint"), "mean_endpoint": ("mean", "endpoint")}
CONTRASTS = {
    "intake_at_robust": ("median_robust", "mean_robust"),
    "intake_at_endpoint": ("median_endpoint", "mean_endpoint"),
    "trend_at_median": ("median_robust", "median_endpoint"),
    "trend_at_mean": ("mean_robust", "mean_endpoint"),
    "combined": ("median_robust", "mean_endpoint"),
    "anes_vs_equation": ("median_robust", "equation"),
}


@dataclass
class Trace:
    profile_id: int
    seed: int
    family: str
    error_band: int
    today: date
    profile: InitialNutritionRequest
    truth: float
    training: bool
    activity_stable: bool
    tissue_trend: bool
    weights: dict
    intake: dict


def development_signal(family, offset, rng):
    drift = -.08 * offset if family == "linear_drift" else 0
    spike = 1.8 if family == "single_spike" and offset == 0 else 0
    return drift + spike + rng.gauss(0, .20), 0, True, True


def evaluation_signal(family, offset, noise):
    """Mechanisms reserved for evaluation, including correlated observation error."""
    week_day = offset % 7
    delta = noise
    if family == "periodic_hydration":
        delta += .45 * sin(offset * .75)
    if family in ("sustained_water_shift", "scale_replacement"):
        delta -= (1.2 if family == "sustained_water_shift" else .85) * (offset >= 12)
    if family == "accelerating_gain":
        delta += 2.4 * ((max(0, 27 - offset) / 27)**2 - 1)
    if family == "saturating_loss":
        delta += 2.5 * (1 - exp(-offset / 14))
    if family == "activity_transition":
        delta += .03 * offset
    bias = 0
    if family == "selective_underreporting":
        bias = -.20 if week_day in (1, 2, 5) else -.06
    if family == "alternating_meal_bias":
        bias = .22 if offset // 7 % 2 else -.22
    measured = family != "irregular_duplicates" or week_day in (0, 2, 3, 6)
    confirmed = family != "weekend_gaps" or week_day not in (0, 1)
    if family == "late_start":
        measured = confirmed = offset < 11
    return delta, bias, measured, confirmed


def dataset(split):
    evaluation = split == "evaluation"
    profiles, families, seeds = (
        (EVAL_PROFILES, EVAL_FAMILIES | dict.fromkeys(SCREENS, False), EVAL_SEEDS)
        if evaluation else (DEV_PROFILES, DEV_FAMILIES, DEV_SEEDS)
    )
    for seed in seeds:
        rng = Random(seed)
        for family, trend in families.items():
            for profile_id, (age, height, weight, sex, activity) in enumerate(profiles):
                for band in (-1, 0, 1):
                    for training in (False, True):
                        fields = dict(age=age, height_cm=height, weight_kg=weight,
                                      equation_sex=sex, activity_level=activity,
                                      pregnant_or_lactating=False, eating_disorder_risk=False,
                                      other_contraindication=False)
                        initial = estimate_initial(InitialNutritionRequest(**fields))
                        truth = initial.estimated_maintenance_kcal_per_day - (
                            band * 210 + rng.uniform(-20 if band == 0 else -50, 20 if band == 0 else 50))
                        if family == "current_disagreement":
                            fields["weight_kg"] += 4
                        profile = InitialNutritionRequest(**(fields | SCREENS.get(family, {})))
                        today = date(2026, 12, 3) + timedelta(days=rng.randrange(84))
                        _, end = closed_window(today)
                        weights, intake = {}, {}
                        scale_noise = 0
                        for offset in range(41, -1, -1):
                            day = end - timedelta(days=offset)
                            scale_noise = .64 * scale_noise + rng.gauss(0, .13)
                            delta, bias, measured, confirmed = (
                                evaluation_signal(family, offset, scale_noise) if evaluation
                                else development_signal(family, offset, rng)
                            )
                            if measured:
                                weights[day] = [weight + delta]
                                if family == "irregular_duplicates" and offset % 2 == 0:
                                    weights[day].append(weight + delta + .09)
                            if confirmed:
                                surplus = (-240 if family in ("saturating_loss", "activity_transition") else 240) if trend else 0
                                intake[day] = (truth + surplus) * (1 + bias) + rng.gauss(0, 70)
                        yield Trace(profile_id, seed, family, band, today, profile, truth, training,
                                    family != "activity_transition", trend, weights, intake)


@dataclass(frozen=True)
class Policy:
    intake_weeks: int = 4
    weight_weeks: int = 4
    stability: float = .0015
    tolerance: float = .15
    weigh_days: int = 3
    cap: int = 100
    leave_one_out: bool = True
    extra_bias: float = 0


def weekly_slopes(sample):
    return [7 * (second-first) / (b-a) for (a, first), (b, second) in combinations(sample, 2)]


def trend_score(weight_weeks, method, leave_one_out=True):
    observed = [reading for group in weight_weeks for reading in group]
    weeks = [tuple(median(values) for values in zip(*group)) for group in weight_weeks]
    level = median(weight for _, weight in weeks)
    if method == "endpoint":
        return abs(weekly_slopes((observed[0], observed[-1]))[0]) / level
    samples = [weeks, *combinations(weeks, len(weeks)-1)] if leave_one_out else [weeks]
    return max(abs(median(weekly_slopes(sample))) for sample in samples) / level


def evidence(trace, weeks):
    _, end = closed_window(trace.today)
    start = end - timedelta(days=7*weeks-1)
    return [[start + timedelta(days=7*i+j) for j in range(7)] for i in range(weeks)]


def weight_readings(trace, weeks=4):
    dates = evidence(trace, weeks)
    selected = [dates[round(i * (weeks - 1) / 3)] for i in range(4)]
    return [[(day.toordinal(), median(trace.weights[day])) for day in week if trace.weights.get(day)]
            for week in selected]


def predict(trace, baseline, method, policy=Policy()):
    """Evaluation-only mirror with factorial and sensitivity switches."""
    if baseline is None:
        return None, "INITIAL_SCREEN_DECLINED"
    if not trace.activity_stable:
        return None, "ACTIVITY_UNCONFIRMED"
    weight_weeks = weight_readings(trace, policy.weight_weeks)
    intake_days = evidence(trace, policy.intake_weeks)
    extra = policy.intake_weeks - 4
    for week, days in zip(weight_weeks, intake_days[extra:]):
        if len(week) < policy.weigh_days:
            return None, "WEIGHT_COVERAGE"
        if any(not isfinite(trace.intake.get(day, 0)) or trace.intake.get(day, 0) <= 0 for day in days):
            return None, "INTAKE_COVERAGE"
    if any(day not in trace.intake or trace.intake[day] <= 0 for days in intake_days[:extra] for day in days):
        return None, "INTAKE_COVERAGE"
    if weight_weeks[-1][-1][0] - weight_weeks[0][0][0] < 21:
        return None, "WEIGHT_COVERAGE"
    levels = [median(value for _, value in week) for week in weight_weeks]
    if abs(trace.profile.weight_kg - levels[-1]) > .02 * median(levels):
        return None, "CURRENT_WEIGHT_MISMATCH"
    intake_method, trend_method = METHODS[method]
    if trend_score(weight_weeks, trend_method, policy.leave_one_out) > policy.stability:
        return None, "WEIGHT_UNSTABLE"
    averages = [mean(trace.intake[d] for d in week) * (1+policy.extra_bias) for week in intake_days]
    center = (median if intake_method == "median" else mean)(averages)
    if abs(center-baseline) > policy.tolerance*baseline or max(averages)-min(averages) > policy.tolerance*center:
        return None, "INTAKE_INCONSISTENT"
    cap = min(policy.cap, .05*baseline)
    candidate = round(baseline + max(-cap, min(cap, .5*(center-baseline))))
    if not 1400 <= candidate <= 4500:
        return None, "INTAKE_INCONSISTENT"
    return candidate, "STABLE_WEIGHT_ESTIMATE"


def error(values):
    return {"mae": mean(map(abs, values)), "rmse": sqrt(mean(x*x for x in values)),
            "signed_error": mean(values)} if values else None


def summarize(rows, key):
    eligible = [r for r in rows if r["equation"] is not None]
    issued = [r for r in eligible if r[key] is not None]
    direction = [r for r in issued if abs(r["equation"]-r["truth"]) > 25 and r[key] != r["equation"]]
    near = [r for r in issued if abs(r["equation"]-r["truth"]) <= 25]
    return {
        "eligible": len(eligible), "issued": len(issued), "abstained": len(eligible)-len(issued),
        "coverage": len(issued)/len(eligible), "abstention_rate": 1-len(issued)/len(eligible),
        "issued_error": error([r[key]-r["truth"] for r in issued]),
        "overall_error": error([fallback(r,key)-r["truth"] for r in eligible]),
        "wrong_direction": sum((r[key]-r["equation"])*(r["equation"]-r["truth"]) > 0 for r in direction),
        "direction_denominator": len(direction), "false_adjustment": sum(abs(r[key]-r["equation"]) > 25 for r in near),
        "false_adjustment_denominator": len(near),
        "increased_absolute_error": sum(abs(r[key]-r["truth"]) > abs(r["equation"]-r["truth"]) for r in issued),
    }


def fallback(row, key):
    return row[key] if row[key] is not None else row["equation"]


def paired(rows, terms):
    """Paired absolute-error contrasts and conditional cluster resampling by axis."""
    error_delta = lambda r: sum(coef*abs(fallback(r,key)-r["truth"]) for coef,key in terms)
    output = {"delta_mae": mean(map(error_delta, rows)), "groups": {}}
    for axis in ("profile", "family", "seed"):
        groups = defaultdict(list)
        for row in rows:
            groups[row[axis]].append(error_delta(row))
        totals = [(sum(values), len(values)) for values in groups.values()]
        rng = Random(34019)
        samples = []
        for _ in range(1500):
            draw = rng.choices(totals, k=len(totals))
            samples.append(sum(total for total,_ in draw)/sum(n for _,n in draw))
        samples.sort()
        output["groups"][axis] = {
            "group_means": {key: mean(values) for key, values in groups.items()},
            "resampling_95": [samples[37], samples[1462]],
        }
    return output


def trend_summary(traces, rows):
    counts = {name: defaultdict(Counter) for name in ("robust", "endpoint")}
    rules = defaultdict(Counter)
    for trace, row in zip(traces, rows):
        rules[trace.family][row["rule"]] += 1
        weeks = weight_readings(trace)
        if row["equation"] is None or min(map(len,weeks)) < 3 or weeks[-1][-1][0]-weeks[0][0][0] < 21:
            continue
        for method in counts:
            detection = trend_score(weeks, method) > .0015
            label = f"{'trend' if trace.tissue_trend else 'stable'}_as_{'trend' if detection else 'stable'}"
            counts[method][trace.family][label] += 1
    return {"detection_by_family": counts,
            "detection_overall": {method: sum(families.values(),Counter()) for method,families in counts.items()},
            "production_rules_by_family": rules}


def evaluate(split):
    traces = list(dataset(split))
    rows, macro_rules = [], Counter()
    screened = passed = energy_checked = energy_failed = 0
    for trace in traces:
        initial = estimate_initial(trace.profile)
        base = initial.estimated_maintenance_kcal_per_day
        actual = infer(initial, trace.today, trace.profile.weight_kg, trace.activity_stable,
                       trace.weights, trace.intake)
        outcomes = {method: predict(trace,base,method) for method in METHODS}
        assert outcomes["median_robust"] == (actual.adaptive_maintenance_kcal_per_day,actual.rule_code)
        row = dict(profile=trace.profile_id, seed=trace.seed, family=trace.family, truth=trace.truth,
                   equation=base, rule=actual.rule_code, initial_rule=initial.rule_code,
                   **{key: pair[0] for key,pair in outcomes.items()})
        rows.append(row)
        goal = "build_muscle" if trace.seed % 2 else "maintain"
        macro = recommend(actual,trace.today,trace.profile.weight_kg,goal,trace.training,{})
        macro_rules[macro.rule_code] += 1
        if trace.family in SCREENS:
            screened += 1
            passed += base is None and actual.adaptive_maintenance_kcal_per_day is None and macro.ranges is None
        if macro.ranges:
            energy_checked += 1
            energy = sum(weight*macro.ranges[k].example for k,weight in (("protein_g",4),("carbs_g",4),("fat_g",9)))
            energy_failed += abs(energy-macro.energy_kcal) > 1e-8
    assert passed == screened and energy_failed == 0
    eligible = [r for r in rows if r["equation"] is not None]
    common = [r for r in eligible if all(r[method] is not None for method in METHODS)]
    contrasts = {name: [(1,a),(-1,b)] for name,(a,b) in CONTRASTS.items()}
    contrasts["interaction"] = [(1,"median_robust"),(-1,"mean_robust"),(-1,"median_endpoint"),(1,"mean_endpoint")]
    sensitivity = {}
    variants = [("default", Policy()), ("trend_full_only", Policy(leave_one_out=False))]
    for field,values in {"intake_weeks": (5,6), "weight_weeks": (5,6), "stability": (.001,.0025), "tolerance": (.10,.20),
                         "weigh_days": (2,5), "cap": (50,150), "extra_bias": (-.05,-.10,-.20)}.items():
        variants.extend((f"{field}={value}",replace(Policy(),**{field:value})) for value in values)
    for name,p in variants:
        sample = [dict(row, candidate=predict(trace,row["equation"],"median_robust",p)[0])
                  for trace,row in zip(traces,rows)]
        sensitivity[name] = summarize(sample,"candidate")
    return {
        "split":split, "cases":len(rows), "seeds":EVAL_SEEDS if split=="evaluation" else DEV_SEEDS,
        "error_bands":dict(Counter("near_zero" if abs(r["equation"]-r["truth"])<=25 else
                                  "over" if r["equation"]>r["truth"] else "under" for r in eligible)),
        "methods":{key:summarize(rows,key) for key in ("equation",*METHODS)},
        "common_issued":len(common),
        "common_errors":{key:error([r[key]-r["truth"] for r in common]) for key in ("equation",*METHODS)},
        "contrasts":{name:{"fallback":paired(eligible,terms),
                           "common":paired(common,terms) if common else None} for name,terms in contrasts.items()},
        "trend":trend_summary(traces,rows),
        "production_rules":Counter(r["rule"] for r in rows),
        "initial_rules":Counter(r["initial_rule"] for r in rows),
        "macro_rules":macro_rules, "macro_energy":{"checked":energy_checked,"failed":energy_failed},
        "safety":{"passed":passed,"screened":screened}, "sensitivity":sensitivity, "patterns":pattern_checks(),
    }



def pattern_checks():
    from app.services.intelligence.macronutrients import GramRange

    ranges = {key: GramRange(low=low, high=high, example=(low+high)/2)
              for key, low, high in (("protein_g",80,120),("carbs_g",200,300),("fat_g",50,80))}
    today = date(2026, 12, 3)
    output = {}
    for key, band in ranges.items():
        for label in ("below", "within", "above", "mixed", "sparse", "bad_label", "implausible"):
            days = {}
            for offset in range(1,15):
                if label == "sparse" and offset % 2:
                    continue
                totals = {k:r.example for k,r in ranges.items()}
                totals[key] = {"below":band.low-1, "above":band.high+1,
                               "mixed":band.low-1 if offset > 7 else band.high+1}.get(label,band.low)
                if label == "implausible":
                    totals = dict(protein_g=10,carbs_g=10,fat_g=0)
                energy = 4*(totals["protein_g"]+totals["carbs_g"])+9*totals["fat_g"]
                days[today-timedelta(days=offset)] = dict(totals,calories=100 if label=="bad_label" else energy)
            result = assess_balance(today,days,ranges,2200)
            pattern = result.nutrients[key].pattern if result.nutrients else None
            expected = {"sparse":("HISTORY_SPARSE","insufficient"),
                        "bad_label":("LABEL_ENERGY_MISMATCH",None),
                        "implausible":("INTAKE_REVIEW",None)}.get(label,("HISTORY_ASSESSED",label))
            assert (result.rule_code,pattern) == expected
            output[f"{key}:{label}"] = {"rule":result.rule_code,"pattern":pattern}
    return output

def chart(title, panels):
    width, height = 800, 70 + sum(43+38*len(rows) for _,rows in panels)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" role="img">',
             f'<title>{escape(title)}</title><rect width="100%" height="100%" fill="white"/>',
             f'<g font-family="sans-serif" fill="#192b3a"><text x="22" y="33" font-size="21">{escape(title)}</text>']
    max_value = max(value for _,rows in panels for _,value in rows)
    y = 62
    for heading, series in panels:
        parts.append(f'<text x="22" y="{y}" font-size="16">{escape(heading)}</text>')
        y += 14
        for label, value in series:
            bar = 390 * value / max_value
            parts.extend((f'<text x="22" y="{y+17}" font-size="14">{escape(label)}</text>',
                          f'<rect x="300" y="{y}" width="{bar:.2f}" height="22" fill="#24637f"/>',
                          f'<text x="{310+bar:.2f}" y="{y+17}" font-size="14">{value:.2f}</text>'))
            y += 38
        y += 29
    return "\n".join([*parts,"</g></svg>"])+"\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--split", choices=("development","evaluation"), default="evaluation")
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    start = perf_counter()
    result = evaluate(args.split)
    print(f"Elapsed including benchmark, sensitivity and resampling: {perf_counter()-start:.3f} s")
    if args.out is None:
        print(json.dumps(result,indent=2,sort_keys=True))
        return
    args.out.mkdir(parents=True,exist_ok=True)
    (args.out/"ANES_EVALUATION_V2_RESULTS.json").write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    labels = {"equation":"Equation", "median_robust":"Median + weekly robust", "mean_robust":"Mean + weekly robust",
              "median_endpoint":"Median + endpoint", "mean_endpoint":"Mean + endpoint"}
    panels = [
        ("All eligible traces, equation fallback", [(labels[k],v["overall_error"]["mae"]) for k,v in result["methods"].items()]),
        ("Common-issued cohort", [(labels[k],v["mae"]) for k,v in result["common_errors"].items() if v is not None]),
    ]
    (args.out/"ANES_EVALUATION_V2_MAE.svg").write_text(chart("Factorial comparison — MAE (kcal/day)",panels),encoding="utf-8")
    bias = [(name, result["sensitivity"][key]["overall_error"]["mae"])
            for name,key in (("Default","default"),("5% extra bias","extra_bias=-0.05"),
                             ("10% extra bias","extra_bias=-0.1"),("20% extra bias","extra_bias=-0.2"))]
    (args.out/"ANES_EVALUATION_V2_BIAS.svg").write_text(chart("Intake bias — overall MAE (kcal/day)",[("With equation fallback",bias)]),encoding="utf-8")


if __name__ == "__main__":
    main()
