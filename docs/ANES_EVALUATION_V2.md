# ANES Stage 7.1 — Revised scientific evaluation

This report addresses the independent technical audit of the original Stage 7 evaluation. The original script, test, results JSON and figure remain available for comparison. Stage 7.1 makes no production, threshold, Flutter or API changes. [Original report](ANES_EVALUATION.md)

**Scope.** This benchmark measures conditional behavior on constructed scenarios. The synthetic reference expenditure is anchored to the initial equation, and the generator artificially imposes intake bias. Independent equation validity remains unmeasured. Real-world accuracy and clinical safety remain unestablished. Stronger external validation requires independently measured energy expenditure.

## Study design

The development split has **144 traces** from four legacy profile templates, three mechanisms and two seeds (20261205 and 51103). Development uses independent scale noise, a steady trace, linear gain or an isolated endpoint spike. The evaluation split has **5,040 traces** from eight different profiles, 13 observation mechanisms, eight safety or missing-context scenarios and five different seeds (731406, 815912, 619929, 446377 and 293801). The profile tuples and mechanism implementations are disjoint between splits. This is a holdout within the revised synthetic experiment. Some scientific phenomena, including water shifts and biased logging, were already investigated in the original Stage 7 work.

The evaluation simulates correlated scale noise (AR(1) coefficient 0.64), periodical hydration, sustained water shifts, accelerating gain, saturating loss, scale replacement, selectively underreported meals, alternating intake bias, weekend gaps, irregular and duplicate weights, late tracking, an activity transition and a current-weight discrepancy. Each trace spans 42 synthetic days ending at a production-aligned observation block. Assessment dates vary across 84 possible days. Each seed, profile, family and assigned error band is crossed with both training statuses. The macro evaluation assigns goals by seed parity. Even seeds use maintain and odd seeds use build muscle. The two statuses have independent noise draws.

The reference expenditure is a controlled simulation value. It is the nominal equation value minus an assigned error of approximately −210, 0 or +210 kcal/day with uniform jitter. The anchors use the unperturbed profile. The current-weight discrepancy changes the measured equation input after the anchor is set, so its realized error can move to another band. The 3,120 equation-eligible traces had 1,040 negative, 960 near-zero (within ±25) and 1,120 positive realized equation errors. Intake generation uses the reference, an imposed imbalance where applicable, the family’s distortion and independent intake noise. The inference functions receive measurements and logged intake, with no access to the assigned reference. This design balances the direction of equation error and **cannot independently validate the equation**.

## Estimators and evaluation

The fixed equation is the production adult equation with existing screening. Four adaptive cells cross **arithmetic mean or median of weekly intake means** with **first-to-last daily-median slope or the production weekly-median slope**. The production trend checks median pairwise slopes on all four weeks and each three-week subset. First-to-last uses the same relative threshold and weight normalization. All four cells apply the same coverage logic, screening, adjustment formula and consistency checks. The intake center enters the consistency checks, so changing the intake method can also affect adaptive issuance.

For initial estimate B and intake center M, the bounded candidate is round(B + clip(0.5 × (M − B), −C, C)), where C is the smaller of 100 kcal/day and 5% of B. The script checks the production cell’s estimate **and decision code** against the evaluation-only implementation on every trace.

Each method reports its own issued cohort. The overall comparison retains the initial equation wherever a method abstains. The common-issued comparison includes only traces issued by **all four adaptive cells**, with the equation evaluated on those same traces. MAE averages absolute residuals, RMSE is the square root of the mean squared residual and signed error is estimate minus reference. Among issued estimates that change the starting estimate and have an absolute starting error above 25 kcal/day, an adjustment is wrong-direction when the adjustment (adaptive estimate minus initial estimate) and the signed starting error (initial estimate minus reference) have the same sign. A false adjustment moves more than 25 kcal/day when the absolute starting error is at most 25 kcal/day. Increased absolute error counts any issued estimate with a larger absolute error than the initial equation. An adjustment can point toward the reference and still increase absolute error if it overshoots far enough. These thresholds describe the benchmark and carry no clinical interpretation.

## Results

All errors are in kcal/day. Common-cohort RMSE and signed error, per-family behavior and full contrast details are in the results JSON.

| Intake + trend | Issued / equation-eligible | Coverage | Issued MAE / RMSE / signed | Fallback MAE / RMSE / signed | Common MAE |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fixed equation | 3,120 / 3,120 | 100% | 144.25 / 173.57 / +4.55 | 144.25 / 173.57 / +4.55 | 136.91 |
| Median + robust (production) | 441 / 3,120 | 14.13% | 104.51 / 129.66 / −36.34 | 139.36 / 168.34 / +1.64 | 105.51 |
| Mean + robust | 441 / 3,120 | 14.13% | 104.43 / 129.78 / −36.54 | 139.35 / 168.36 / +1.62 | 105.42 |
| Median + endpoint | 694 / 3,120 | 22.24% | 101.87 / 127.23 / −36.31 | 136.05 / 165.04 / +0.80 | 105.51 |
| Mean + endpoint | 694 / 3,120 | 22.24% | 101.80 / 127.32 / −36.51 | 136.03 / 165.05 / +0.76 | 105.42 |

![Factorial comparison on all eligible and common-issued traces](ANES_EVALUATION_V2_MAE.svg)

Of the 441 production issues, 46/280 changed estimates with a material initial error moved in the wrong direction, 50/161 near-reference issues changed by more than 25 kcal/day and 139/441 increased absolute error. The production abstention rate was 85.87%. The selective-underreporting family still issued 96/240 previews. All 1,920 expected screen or availability declines withheld estimates and macro ranges. All 3,120 issued macro examples met the energy identity 4P + 4C + 9F within 10⁻⁸ kcal. The corpus exercised seven initial rules, eight adaptive rules and four macro recommendation rules. Existing regression tests address missing macro context and infeasible splits. Twenty-one explicit pattern cases cover protein, carbohydrate and fat with above, within, below, mixed, sparse, inconsistent-label and implausible-intake outcomes.

### Paired differences and uncertainty

Each entry is left minus right in MAE. Negative favors the left method on that cohort. Resampling intervals use 1,500 draws with replacement of whole groups, separately by profile, family and seed (seed 34019). For each draw, pool all selected paired differences and take their mean. The central 95% resampling ranges are conditional on the other two dimensions. The crossed groups are small and dependent through a shared generator. These ranges describe sensitivity to the sampled groups. They are neither joint uncertainty bounds nor significance tests.

| Contrast | Fallback ΔMAE | Profile range | Family range | Seed range | Common ΔMAE |
| --- | ---: | ---: | ---: | ---: | ---: |
| Median − mean, robust fixed | +0.01 | −0.01 to +0.03 | −0.03 to +0.07 | −0.01 to +0.02 | +0.09 |
| Median − mean, endpoint fixed | +0.02 | −0.01 to +0.05 | −0.03 to +0.07 | −0.01 to +0.04 | +0.09 |
| Robust − endpoint, median fixed | +3.31 | +2.43 to +4.22 | −1.23 to +7.89 | +2.84 to +3.84 | 0.00 |
| Robust − endpoint, mean fixed | +3.32 | +2.45 to +4.21 | −1.22 to +7.91 | +2.86 to +3.85 | 0.00 |
| Production − mean + endpoint | +3.33 | +2.47 to +4.21 | −1.26 to +7.99 | +2.87 to +3.86 | +0.09 |
| Production − fixed equation | −4.89 | −5.64 to −4.26 | −14.65 to +4.86 | −5.20 to −4.63 | −31.40 |

At either fixed intake method, the two trend policies partition the 3,120 equation-eligible traces into **379 shared issues, 315 endpoint-only issues, 62 robust-only issues and 2,364 shared abstentions**. The trend policies produce identical estimates on the 379 shared issues when intake is fixed. The intake contrast on this cohort is +0.09 kcal/day, with ranges of −0.04 to +0.23 by profile, −0.27 to +0.41 by family and −0.07 to +0.20 by seed. The difference-of-differences interaction is −0.006 kcal/day with fallback and zero on this common cohort. The endpoint policy’s lower fallback MAE comes from differences in which cases receive an adaptive estimate and which retain the equation. Shared issues and shared abstentions contribute zero to the trend contrast at fixed intake. The sign of the comparison can change when scenario families are reweighted. [All paired contrasts and group estimates](ANES_EVALUATION_V2_RESULTS.json)

### Weight-trend detection and actual abstention

Trend detection is evaluated independently of the calorie and activity gates on equation-eligible traces meeting production weight coverage. Of the 3,120 equation-eligible traces, 240 late-start traces lack trend coverage. The remaining 2,880 include 2,160 tissue-stable and 720 tissue-trending cases. The stable denominator includes all nine sufficiently observed stable families, including sustained water shift, scale replacement and current-weight disagreement. Activity transition supplies a generated downward tissue trend. Production abstains on its activity check before computing the trend.

| Trend method | Correct stable / stable | Correct trend / trend | Overall accuracy | Water shift labeled trending |
| --- | ---: | ---: | ---: | ---: |
| Robust weekly trend | 907 / 2,160 | 716 / 720 | 56.35% | 240 / 240 |
| First-to-last trend | 1,420 / 2,160 | 705 / 720 | 73.78% | 239 / 240 |

On the **240 sustained-water cases**, production returned **WEIGHT_UNSTABLE 240 times**. A trend call on a trace labeled tissue-stable is a false detection under the synthetic labeling scheme. Production withholds the adaptive estimate when the observed weight trend crosses its stability threshold. Detection accuracy and adaptive abstention answer different questions.

## Sensitivity

All variants are offline simulations. The intake-window experiment extends only intake evidence to five or six weeks. The weight-window experiment draws four approximately evenly spaced weekly bins from a five- or six-week period, preserving the number of medians, subset sizes, weighing requirements, minimum span threshold and intake window. Those bins change which observations are used and how far apart they are. This isolates lookback from the number of weekly statistics, and does not model a contiguous five- or six-bin production policy. The leave-one-out experiment removes that requirement within the same four weeks. Other rows vary one threshold or extra intake bias at a time. The 5% relative cap remains fixed and the tolerance parameter applies to both intake consistency comparisons.

| Variant | Issued | Overall MAE | Increased absolute error |
| --- | ---: | ---: | ---: |
| Default | 441 | 139.36 | 139 |
| Intake observation 5 / 6 weeks | 441 / 441 | 139.35 / 139.34 | 135 / 131 |
| Weight observation 5 / 6 weeks, four sampled bins | 649 / 678 | 136.76 / 136.00 | 195 / 193 |
| Full trend only, same four weeks | 775 | 134.53 | 219 |
| Stability 0.10% / 0.25% per week | 232 / 734 | 141.50 / 135.27 | 69 / 210 |
| Intake tolerance 10% / 20% | 331 / 476 | 139.82 / 138.24 | 89 / 139 |
| Minimum weigh days 2 / 5 per week | 441 / 296 | 139.36 / 142.42 | 139 / 120 |
| Absolute cap 50 / 150 kcal/day | 441 / 441 | 141.75 / 139.25 | 139 / 139 |
| Extra underreporting 5% / 10% / 20% | 372 / 261 / 92 | 143.11 / 149.20 / 147.20 | 164 / 239 / 92 |

![Overall MAE under extra intake bias](ANES_EVALUATION_V2_BIAS.svg)

With 10% additional intake underreporting, production’s fallback MAE exceeded the equation’s 144.25 kcal/day. At 20%, all 92 issued estimates increased absolute error. The overall MAE was lower than at 10% because many more traces returned to the equation. The sensitivity table supplies no basis to tune production thresholds.

## Scientific rationale and limitations

The adult equation is from NASEM Table 5-16. Dynamic energy balance, short-term water fluctuations and dietary misreporting motivate the scenarios. They do not calibrate the generator, validate its imposed energy offsets or establish the correct ANES gates. Adult dietary reference ranges and sports-nutrition evidence inform Stage 4. A matched macro energy sum verifies arithmetic, while nutritional adequacy requires different evidence. [NASEM](https://www.nationalacademies.org/read/26818/chapter/7) · [Hall et al.](https://pubmed.ncbi.nlm.nih.gov/21872751/) · [Bhutani et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC5506524/) · [OPEN study](https://pubmed.ncbi.nlm.nih.gov/12835280/) · [Macronutrient references](ANES_STAGE4.md)

Eight templates and five seeds do not represent a clinical population. Scenario families are equally enumerated and their prevalence is unknown. Anchoring the synthetic expenditure to the initial equation deliberately controls starting error. The generator constructs reported intake from that reference, then imposes the scenario-specific bias. Real logging errors may depend on activity, time and user behavior in ways the benchmark omits. No comparison to commercial systems is supported. A stronger external validation study would prespecify its evaluation plan, collect independently measured energy expenditure from consenting participants and run paired analyses across participants or cohorts. Software tests cover the specified fixture behavior. Real-world accuracy, clinical safety and live-provider behavior remain open.

## Reproduction

The independent audit verified **Python 3.14.0** for the backend and **Flutter 3.41.4** for the focused mobile tests. The repository’s [Flutter lockfile](../mobile/pubspec.lock) records exact package versions, including `flutter_riverpod` 2.6.1, `flutter_lints` 6.0.0, `matcher` 0.12.18 and `test_api` 0.7.9. Its Dart and Flutter SDK entries specify version ranges. [Backend requirements](../backend/requirements.txt) specify minimum versions. The original Stage 7.1 reference run lacks an exact interpreter and SDK record, a resolved dependency inventory and a host specification. The versions verified in the audit and the repository lockfile describe the available reproduction environment.

Run these commands from the backend directory with the project development dependencies installed. Each invocation of this block uses fresh scratch directories.

```powershell
$scratch = Join-Path $env:TEMP ('anes71-' + [guid]::NewGuid().ToString('N'))
$first = Join-Path $scratch 'first'
$second = Join-Path $scratch 'second'
python -m scripts.eval_anes_stage71 --split development --out (Join-Path $scratch 'development')
python -m scripts.eval_anes_stage71 --out $first
python -m scripts.eval_anes_stage71 --out $second
Get-FileHash (Join-Path $first '*'), (Join-Path $second '*')
python -m pytest -q
```

From mobile, run `flutter test --no-pub test/nutrition_preview_test.dart test/nutrition_history_test.dart test/bodyweight_history_test.dart test/ates_stage6_test.dart`. The two JSON and SVG runs are deterministic. Wall time is printed separately and covers generation, replay, sensitivity and resampling. All evaluation and test requests use synthetic fixtures or fake providers. [Machine-readable results](ANES_EVALUATION_V2_RESULTS.json)

The full backend suite passed **249 tests** with one TestClient deprecation warning. The four focused Flutter files passed **19 tests**. Two evaluation runs produced byte-identical JSON and both byte-identical SVGs. Wall times were 23.406 and 23.333 seconds, including resampling. An independent pass called the production estimator and used separate scoring arithmetic to verify issued and fallback MAE, RMSE and signed error, common-cohort metrics and production rule counts.

Stage 7.1 added the evaluation script, regression tests, this report, the V2 results JSON and two V2 SVGs. The original Stage 7 report and shared context gained links to this work. The original JSON, chart, script and test are preserved.
