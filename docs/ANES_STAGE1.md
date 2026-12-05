# Adaptive Nutrition Engine (ANES) — Stage 1

The data audit below describes the Stage 1 baseline. See [Stage 2](ANES_STAGE2.md) for historical data collection and coverage.

Stage 1 is an authenticated, read-only preview of adult maintenance energy needs. It uses local deterministic rules and has zero provider cost. It does not generate a deficit, surplus, macro prescription, or target update. It has no new tables, writes, background jobs, or migration. The existing calorie display and ATES remain on their current contracts.

## Data audit

| Signal | Current source | Implication |
| --- | --- | --- |
| Age, height, bodyweight, goal | Nullable account snapshot in /auth/me | No measurement date or weight series. A recorded age below 19 blocks a preview even if a different adult age is submitted. The preview otherwise uses freshly confirmed request values. |
| Dated bodyweight | Flutter LocalBodyWeightRepository, in account-scoped SharedPreferences | Backend receives no dated measurements. Workout set weight is lifted load. |
| Calorie target | Flutter NutritionTargetsCalculator | Calculated locally with an activity default and goal offset. The API has no authoritative target or target history. |
| Activity | Stored workout sessions and /stats/activity | Covers logged training. Whole-day physical activity level (PAL) is unavailable. |
| Intake | Meals reference foods with amounts in grams, and daily totals scale per-100 g nutrients | Log entries and sums establish recorded intake only. Empty /meals totals are a display convention. /stats/nutrition omits dates without entries. |
| Completeness and contraindications | No daily completeness record or screening fields | Meal counts, meal types, blank days, and existing profile fields cannot establish eligibility or complete intake. |

## Formula and guardrails

The [2023 National Academies Dietary Reference Intakes for Energy](https://www.nationalacademies.org/read/26818/chapter/7) Table 5-16 supplies eight adult EER equations, stratified by equation sex and usual PAL. These use age in years, height in cm and bodyweight in kg to predict total daily expenditure for maintenance. The adult equations start at 19. The reported model RMSE is 246 kcal/day for women and 339 for men (Table 5-6). The API returns this population-level error metric. Individual error can be larger, especially with a poorly chosen activity category. The RMSE is neither a personalized confidence interval nor a target range.

The contraindication screen is self-reported. Use affirmative answers for pregnancy or lactation, current or past eating disorder or concern about disordered eating, or a situation requiring individualized nutrition care (for example a clinician-directed diet, medicines affecting nutrition, recent bariatric surgery or unexplained weight change). Unknown answers block the estimate. The BMI cutoff of 18.5 borrows an adult screening threshold as a conservative product guard, including at age 19. It is not a diagnosis. The input bounds and 1,400–4,500 kcal/day output window are provisional engineering limits, not clinical targets or validated safety thresholds. The engine declines outside the window rather than clamping the number. [CDC adult BMI categories](https://www.cdc.gov/bmi/adult-calculator/bmi-categories.html)

## Flutter integration and handoff for Nour

Signed-in users can open the preview from Nutrition. Flutter collects the measurements and self-reported eligibility in a transient form, supports English and Arabic, and sends the request on explicit submission. Closing the preview clears the inputs and result.

Call POST /intelligence/nutrition/initial-estimate with the user's bearer token only when they explicitly request a preview. The API contract is [generated OpenAPI](openapi.json). Confirm current measurements even if prefilled from profile or a dated local entry. Let users skip the equation category or activity when unsure. Do not select either by default. Activity describes a typical whole day, including work, commuting and household activity. Use the adult category examples to inform English and Arabic labels. [Health Canada PAL categories and examples](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/equations-estimate-energy-requirement.html)

Example JSON request (test fixture):

    {"age":30,"height_cm":170,"weight_kg":70,"equation_sex":"female","activity_level":"inactive","pregnant_or_lactating":false,"eating_disorder_risk":false,"other_contraindication":false}

Each screening answer is true, false or null. Leave unanswered values null or omit the field. Avoid persisting, caching, sending to analytics, or passing screening answers into coach chat.

HTTP 200 returns status, rule_code, rule_version, estimated_maintenance_kcal_per_day and model_rmse_kcal_per_day. Both numeric fields are null on a decline. HTTP 401 means reauthenticate, and 422 means fix invalid request fields. Localize by rule_code, with a generic unavailable message for unknown codes. Show a successful result as an approximate maintenance preview and keep it separate from the existing target.

| Rule code | Suggested meaning |
| --- | --- |
| NASEM_2023_ADULT_EER | Initial estimate using current measurements and usual activity. |
| AGE_OUTSIDE_ADULT_EQUATION | This preview is available from age 19. |
| CONTRAINDICATION_REPORTED | This preview is unavailable based on the screening answers. |
| ELIGIBILITY_UNKNOWN | Confirm age and answer the eligibility questions to continue. |
| INPUTS_REQUIRED | Confirm the measurements, equation category and activity level. |
| LOW_BMI_REVIEW | This preview is unavailable for the supplied measurements. |
| ESTIMATE_OUTSIDE_PREVIEW_RANGE | This preview is unavailable for the supplied inputs. |

## Offline evaluation and prerequisites for the adaptive stage

1. Run the backend suite offline. Unit fixtures check all eight equations and the decline gates. Authenticated API tests exercise validation, refusal, provider independence and profile preservation. Before exposing the feature, have the supervisor review the screening copy, activity classification and local population applicability. If consented measured expenditure data are available at zero cost, compare mean absolute error, signed bias and decline rates by age bracket, equation category and PAL. Synthetic fixtures verify behavior and cannot validate individual accuracy.
2. Define explicit opt-in transport for dated scale observations and user-confirmed intake completeness by local calendar day. Default every day to unknown. Bind completion to the current meal revision and invalidate it on edits/deletes. Exclude current, future, incomplete and empty days from intake evidence. Keep user ownership and time-zone policy explicit. A day marked complete can still underreport intake. [National Academies review of intake measurement error](https://www.ncbi.nlm.nih.gov/books/NBK591024/)
3. Evaluate a separate adaptive maintenance estimate only after these inputs exist. A candidate offline gate is four consecutive closed calendar weeks, at least three separately dated weights per week spanning at least 21 days overall, and at least six explicitly complete intake days in each week. Require coverage across weekdays and weekends and decline when gaps or instability leave the direction ambiguous. Compare robust weekly weight medians and a median of pairwise weekly slopes. Use a robust intake summary across confirmed days, and abstain if conclusions change when a week is removed. Weight changes can reflect water and other factors. Avoid a fixed kcal-per-kg conversion. [Hall et al., dynamic energy balance model](https://stacks.cdc.gov/view/cdc/33652)
4. Replay stable, rising, falling and noisy synthetic series offline, including water spikes, clustered missing days, known intake bias, duplicate weights, meal edits and target or activity changes. Compare against keeping the initial estimate fixed. Measure estimate error where ground truth exists, false adjustments on stable series, directional errors and abstention. Candidate adjustments would be limited to the smaller of 100 kcal/day or 5% of the previous estimate per fresh non-overlapping window, with a separate adaptive status, uncertainty and rule codes. Treat these counts, windows and bounds as test candidates pending evaluation. No automatic application or production adaptation in Stage 1.
