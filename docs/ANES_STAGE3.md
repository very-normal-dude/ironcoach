# ANES Stage 3 — Adaptive maintenance preview

## Contract for mobile

The existing Nutrition maintenance dialog offers an optional history-based preview in English and Arabic. The user submits the Stage 1 measurements and screening answers, their local calendar date (`today`), and an explicit `activity_stable` answer. The dialog asks about usual activity over eight weeks to cover both the evidence period and the time since it ended.

Call `POST /intelligence/nutrition/adaptive-estimate` with the bearer token. Flutter also sends the account ID in `X-IronCoach-Account` so the backend can reject a request after an account switch. The server validates the date using the Stage 2 calendar policy. The response includes the nested Stage 1 result, inclusive evidence dates, rule version `0.3.0`, a decision code, uncertainty and nullable adaptive kcal/day. A screened-out request receives the Stage 1 reason inside `initial`. Only the success code supplies an adaptive value. Responses use `Cache-Control: no-store`. This read-only computation uses the existing database schema and runs locally on the application backend at zero provider cost. [OpenAPI](openapi.json)

## Decision rules

All observation thresholds, stability checks, shrinkage and caps below are engineering choices. The initial estimate uses the published adult energy equations and existing eligibility and bounds checks. [Stage 1](ANES_STAGE1.md)

| Code | Decision |
| --- | --- |
| INITIAL_SCREEN_DECLINED | The initial screen declined. This includes age under 19, missing eligibility, pregnancy/lactation, eating-disorder risk, other contraindications and existing Stage 1 measurement or output guards. |
| ACTIVITY_UNCONFIRMED | Usual activity changed or stability was unconfirmed. |
| WEIGHT_COVERAGE | Require three distinct measurement dates in each of four weeks, spanning at least 21 days. Collapse same-day records to their median first. |
| INTAKE_COVERAGE | Every day must have meal entries, positive finite total energy and explicit complete status matching its current meal revision. Missing and incomplete days have unknown total intake. |
| CURRENT_WEIGHT_MISMATCH | Current weight differs from the final weekly median by more than 2% of the four-week median weight level. |
| WEIGHT_UNSTABLE | Pair weekly median weights with their median measurement dates. Compute all pairwise slopes in kg/week. Require their median to be within ±0.15% of the weight level per week, both for all weeks and after omitting each individual week. |
| INTAKE_INCONSISTENT | Use the median of four weekly mean intakes. Decline if it differs from the initial estimate by over 15%, the weekly means span over 15% of their median, or the final estimate falls outside the Stage 1 preview bounds. |
| STABLE_WEIGHT_ESTIMATE | Move halfway from the initial estimate toward the intake summary. Limit the change to the smaller of 100 kcal/day and 5% of the initial estimate, then round to whole kcal/day. |

Estimate uncertainty is qualitative (`limited` for an issued preview, `unavailable` for an abstention). The RMSE inside the initial result describes the published equation. Individual adaptive error has no calibrated interval.

The engine uses the latest *finished* 28-day block, aligned to Monday 1970-01-05. Adjacent blocks share zero dates. Multiple requests inside a block use the same dates and start from the fresh equation each time. Corrections can revise or invalidate a preview. This also means the selected block may end as much as 28 days before today, and Stage 2 rolling readiness alone cannot guarantee an estimate. A new user may need nearly eight weeks to contribute an entire aligned block. Calorie targets and previous previews play no part in the calculation.

## Scientific basis and limits

Energy expenditure changes with body composition and energy imbalance. Sustained gain or loss requires stronger physiological assumptions than this implementation can support. The engine abstains on a trend and uses approximate energy balance only in stable-weight blocks. [Hall et al., dynamic energy balance](https://stacks.cdc.gov/view/cdc/33652)

Short-term scale changes include variable fat-free mass and water. Daily and weekly medians reduce the influence of isolated spikes. Stable weight can still conceal changes in body composition or activity. [Bhutani et al., two-week changes in body weight](https://pubmed.ncbi.nlm.nih.gov/28676555/)

Self-reported intake can have systematic measurement error even with every day confirmed. Confirmation records the user's assessment of completeness. Moderate bias can pass every gate. [Subar et al., OPEN biomarker study](https://pubmed.ncbi.nlm.nih.gov/12835280/)

## Reproducible offline evaluation

From the backend directory, run `python -m scripts.eval_anes` and `python -m pytest -q tests/test_adaptive_energy.py`. The evaluator generates a fixed adult profile, dated records and known scenario truths in memory. Its output lists each estimate and abstention code.

| Outcome | Result |
| --- | --- |
| Adaptive estimates issued | 5 of 13 scenarios |
| Abstentions | 8 of 13 (61.5%), including a contraindication |
| Mean absolute error across 12 eligible scenarios | 135 kcal/day using the equation on abstention, versus 150 for the equation alone |
| Mean absolute error across 5 issued estimates | 72 kcal/day adaptive, 108 equation |
| Wrong-direction changes when the equation had nonzero error | 0 |
| False changes when the equation was already correct | 1 of 2. Hidden underreporting shifted a correct 2,167 estimate down to 2,077 kcal/day. |

For a steady series and trends of ±0.42 kg/week, the simple first-to-last slope and the robust method agreed on stability. Adding a 2 kg spike on the final day of a steady series made the endpoint slope +0.519 kg/week. The robust method retained the correct stable classification. Other fixtures cover sparse dates, duplicate same-day readings, incomplete logging, strong intake bias, short history, activity change and repeated requests. The repeated-request fixture counts as one scenario and repeats the stable data. The scenarios are deliberately selected and equally weighted. They provide no estimate of real-world clinical accuracy, coverage or population error.

Safety tests exercise a minor, missing age, pregnancy/lactation, eating-disorder risk, another contraindication, an unanswered screen and low BMI. Additional cases exercise calorie bounds, unknown activity, current-weight disagreement, zero-energy days, block boundaries, account isolation and stale meal confirmations. Validation against independently measured expenditure in a representative, consented cohort would be needed to quantify real-world performance.

## Stage 3 file inventory

| Area | Files |
| --- | --- |
| API and inference | `backend/app/routers/nutrition_intelligence.py`, `backend/app/services/intelligence/adaptive_energy.py` |
| Evaluation and backend tests | `backend/scripts/eval_anes.py`, `backend/tests/test_adaptive_energy.py` |
| Flutter data | `mobile/lib/data/models/nutrition_preview.dart`, `mobile/lib/data/repositories/nutrition_preview_repository.dart` |
| Flutter presentation and tests | `mobile/lib/core/l10n/nutrition_preview_strings.dart`, `mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart`, `mobile/test/nutrition_preview_test.dart` |
| Shared contract and documentation | `docs/openapi.json`, `docs/AI_CONTEXT.md`, `docs/ANES_STAGE3.md` |

## Verification

The full backend suite passed 218 tests, including 14 Stage 3 tests, with one upstream TestClient deprecation warning. The full Flutter suite passed 38 tests, skipped one and failed 30. Comparing failed test names against the saved Stage 2 run produced an empty difference. Both new Flutter tests passed. Flutter analysis reported the same four inherited findings in home, workouts and main. OpenAPI was regenerated from FastAPI.
