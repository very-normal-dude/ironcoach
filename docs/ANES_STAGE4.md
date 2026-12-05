# ANES Stage 4 — Maintenance macronutrient preview

The Nutrition maintenance dialog can show daily protein, carbohydrate and fat ranges, one energy-matched combination in grams, and a comparison with confirmed food logs. Users choose their current goal and answer whether they regularly train with resistance. These answers apply to this preview only.

## Inputs and maintenance selection

`POST /intelligence/nutrition/macronutrients` accepts the Stage 3 request fields plus nullable `goal` and `resistance_training`. The app uses the four onboarding goals (`maintain`, `build_muscle`, `gain_strength`, `lose_fat`). It asks for the current goal because profile goals are optional and can contain free text. Whole-day activity enters the energy equation separately from resistance training. The endpoint requires authentication and supports the account-switch header and local-date check used by Stage 2. Response caching is disabled. [API contract](openapi.json)

The backend computes the Stage 3 preview against the signed-in user's history on each request. It selects a valid adaptive value first, then an eligible Stage 1 equation estimate. The response includes both the selected source and the underlying maintenance decision. All goals use maintenance energy. Home and Progress continue to own their existing Flutter target calculator. This endpoint performs no writes, uses no model provider, and adds no schema migration.

## Evidence and calculation

Adult reference values include protein at 0.8 g/kg/day and digestible carbohydrate at 130 g/day. The adult acceptable macronutrient distribution ranges are 10–35% of energy from protein, 45–65% from carbohydrate and 20–35% from fat. The product checks both the carbohydrate reference floor and the percentage range. [Health Canada DRI tables](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/reference-values-macronutrients.html)

The ISSN position stand gives 1.4–2.0 g/kg/day for most healthy exercising individuals. A resistance-training meta-analysis found a breakpoint around 1.6 g/kg/day in the relationship between total protein intake and gains in fat-free mass. Its population-level result has uncertainty. [ISSN position stand](https://pmc.ncbi.nlm.nih.gov/articles/PMC5477153/) · [Morton et al.](https://pubmed.ncbi.nlm.nih.gov/28698222/)

| Rule version 0.4.0 | Protein band before energy constraints |
| --- | --- |
| ADULT_RANGE | 0.8–1.6 g/kg/day with regular resistance training answered no. The upper endpoint is a product choice, not a population requirement. |
| TRAINING_RANGE | 1.4–2.0 g/kg/day for confirmed regular resistance training. |
| STRENGTH_GOAL_RANGE | 1.6–2.0 g/kg/day when training is confirmed and the goal is building muscle or strength. Using 1.6 as this subgroup's lower display bound is an engineering choice. |

The solver intersects the protein band with the energy constraints. It enumerates whole grams of protein and the feasible whole-gram fat endpoints at each protein amount. Carbohydrate supplies the remaining energy using the general 4/4/9 kcal per gram factors for protein/carbohydrate/fat. The displayed limits are the attainable extrema for each nutrient separately. Independently choosing all three maxima would exceed the energy budget. The example uses the midpoint of two feasible combinations and matches the selected energy exactly before display rounding.

## Eligibility and uncertainty

An unavailable Stage 1 result yields `SCREEN_DECLINED`; the nested decision identifies the reason. The screen covers age under 19, missing eligibility, pregnancy/lactation, eating-disorder risk, other contraindications, low BMI and input/output bounds. Missing training status or goal yields `CONTEXT_REQUIRED`. Incompatible energy and bodyweight constraints yield `NO_FEASIBLE_SPLIT`. Abstentions contain no macro ranges. Issued ranges carry qualitative `limited` uncertainty. They depend on estimated expenditure, self-reported screening and training context. They supply no specialized endurance fueling, therapeutic diet, weight-loss deficit or micronutrient assessment.

## Recorded intake

The comparison uses the 14 finished local dates preceding today. Stage 2 must report complete status against the exact current meal revision, with at least one entry. Serving grams scale the food database's per-100-g nutrient values. The code uses the same portion rounding as the meals screen. A missing, incomplete, empty or invalidated log contributes no observation.

The API returns confirmed and usable day counts, date bounds and per-nutrient medians across usable days. At least five usable days in **each** seven-day half are required to assess persistence. At least 75% of days in **both** halves must fall on the same side of the range, or within it, to receive that label. Other adequately observed series are mixed. Sparse history can supply a descriptive median while its pattern stays unavailable. With zero usable days the response has no recorded nutrient values.

Nonfinite or negative totals, nonpositive food energy or a difference over 20% between recorded food energy and energy from macros trigger `LABEL_ENERGY_MISMATCH`. Confirmed days outside 0.5–2 times estimated maintenance trigger `INTAKE_REVIEW`. Such days are excluded from medians. Any excluded confirmed day suspends persistent-pattern classification. These tolerances, duration and persistence thresholds are engineering heuristics. Food-specific energy factors, fiber, alcohol, uneven logging, portion error and selective confirmation can affect comparisons. Even mathematically consistent logs can underreport intake. An out-of-range recorded pattern describes the submitted records and does not diagnose a deficiency.

## Reproduction

Run `python -m pytest -q` and `python scripts/export_openapi.py` from the backend. Run `flutter test test/nutrition_preview_test.dart test/nutrition_history_test.dart test/bodyweight_history_test.dart` from mobile. The engine tests exercise source selection, safety screens, feasible and infeasible splits, energy conservation, persistence, sparse and inconsistent records. Authenticated API tests exercise per-account history, changed meal confirmations, server-derived energy and profile preservation. Bilingual widget tests exercise the normal Nutrition dialog. These tests establish software behavior; clinical performance has not been measured.


## Verification results

The backend suite passed 235 tests including 17 Stage 4 tests, with one upstream TestClient deprecation warning. The three preview, nutrition history and bodyweight Flutter test files passed all 12 tests after final copy edits. The full Flutter run passed 40, skipped one and failed the same 30 named tests as Stage 3. Flutter analysis reported the same four inherited findings. Comparing generated OpenAPI with Stage 3 found all 41 prior paths and 59 prior schemas identical.

For the synthetic 70 kg, 2,167 kcal/day adult example without resistance training, the resulting ranges were 56–112 g protein, 244–352 g carbohydrate and 49–84 g fat. The returned example of 84 g protein, 298 g carbohydrate and 71 g fat supplies exactly 2,167 kcal under 4/4/9 accounting.
