# ANES Stage 7 — Scientific and technical evaluation

This is the original Stage 7 evaluation. The Stage 7.1 report describes the revised design and presents a new dataset, so its metrics should be compared within that study. [Revised evaluation](ANES_EVALUATION_V2.md)

## Research questions

How much does stable-weight adaptation change maintenance-estimate error under controlled assumptions? How often does it decline, and which unreliable histories pass? Do the calculation, storage and chat boundaries behave as specified?

The evaluation has three levels. Software tests check contracts and safety branches. Synthetic replay measures behavior under known, constructed reference values. Clinical validation would require independent human observations and is outside this evaluation.

## Methods and dataset

The offline benchmark calls the production equation, adaptive and macronutrient functions directly. Evaluation-only counterfactuals mirror the current adaptive policy. The script checks that the default mirror reproduces the production output on every replay. The API tests exercise database-backed readiness, snapshots, feedback, authorization and chat. Provider tests use fake responses.

The development seed is 20261205 with 276 traces. The separate evaluation seed is 731406 with 2,208 traces, 96 per family. Both splits share the same generator, profile templates and scenario definitions. The original 13-case Stage 3 harness remains a development regression check. This split reduces reuse of individual draws and does not provide external validation.

Six fictional adult templates vary age, equation category, height, weight and activity. An explicit reference expenditure center is assigned to each template independently of ANES. For each trace, draw uniform expenditure variation of ±230 kcal/day around that center. Generate 42 daily dates with independent Gaussian observation noise of 0.20 kg and intake noise of 65 kcal/day. Synthetic tissue weight trends are ±0.075 kg/day and paired with ±300 kcal/day recorded imbalance as test signals. They are separate scenario parameters, with no claimed physiological conversion. Water-only disturbances add a 1.8 kg endpoint spike or a 0.9 kg shift in the final 12 days. Missingness is deliberately structured. Some dates contain duplicate measurements, irregular spacing or missing confirmations. Complete logs include unbiased intake, 8% or 25% systematic underreporting, and alternating ±22% weekly distortions. Activity changes trigger the stability flag and current-weight mismatch adds 3 kg to the submitted weight. Resistance training and goals vary deterministically.

Expected outcomes come from the generating process and prespecified test cases. The trend labels refer to underlying tissue stability, so a water-only shift can register as a trend despite stable tissue. Gain and loss should abstain. Partial intake, insufficient weights or history, inconsistent intake, activity changes and a current-weight discrepancy should fail their gates. Systematic underreporting is an adversarial data-quality case. It can evade a completeness check. The safety families include age under 19, pregnancy/lactation, eating-disorder risk, unknown screening, another contraindication, low BMI, missing required context and an out-of-range equation estimate.

## Algorithms and comparison

- **Stage 1.** EER = intercept + age coefficient × age + height coefficient × height in cm + weight coefficient × mass in kg. Select published coefficients by equation category and activity. IronCoach applies its own eligibility and preview bounds. The equation baseline uses this exact same estimate and screening. Its reported RMSE is a population statistic. [NASEM Table 5-16](https://www.nationalacademies.org/read/26818/chapter/7)
- **Stage 2.** A rolling 28-day readiness check requires at least three distinct weights per week spanning 21 days and six usable confirmed intake days per week including a weekend day. Complete status requires a current meal revision. Stage 3 uses a separate aligned block and requires every day to be complete and positive.
- **Stage 3.** In the latest finished four-week block, take daily weight medians and pair weekly median weights with their median dates. The weekly slope is the median of 7 × weight difference / elapsed days across pairs. Require the absolute slope to be at most 0.15% of weight level per week using all weeks and after dropping each week. Require current weight agreement and intake consistency. Let B be initial EER, M the median of weekly mean intake and C = min(100 kcal/day, 0.05 × B). The estimate is round(B + clip(0.5 × (M − B), −C, C)). When no adaptive result is issued, the overall comparison retains the initial equation. [Stage 3](ANES_STAGE3.md)
- **Simple comparator.** Keep the same screens, coverage, stability threshold, consistency gates, shrinkage and cap. Substitute the arithmetic mean of daily intake and the first-to-last slope of daily median weights. The trend-only comparison applies both trend methods to the same eligible trace families without the calorie gates.
- **Stage 4.** Use the adaptive estimate if issued, otherwise the eligible equation. Enumerate protein and fat amounts satisfying weight-based protein and adult energy-share constraints. Solve carbohydrate as (energy − 4P − 9F)/4. Check 4P + 4C + 9F on the returned example. Compare recorded intake over two finished weeks with at least five usable days per week. Persistent status requires at least 75% agreement in each week. [Stage 4](ANES_STAGE4.md)
- **Stages 5–6.** Check persistence and immutability with authenticated API tests, including concurrent retries, first feedback, deletion and schema rollback. Check consent, minimization, ownership, refusal of deleted records and shared quotas with fake-provider requests. A contradictory reply must leave application records untouched. [History](ANES_STAGE5.md) · [Discussion](ANES_STAGE6.md)

## Results

All errors are in kcal/day. Signed error is estimate minus reference. Issued estimates are scored on their own cohort. The equation is also scored on each method’s issued cohort to expose selection effects. The fixed baseline issues for all 1,440 eligible traces. Adaptive and simple coverage are calculated on these same 1,440, with the 768 screened cases reported separately.

| Method | Issued / eligible | Abstention | Issued MAE / RMSE / signed | Equation MAE on issued cohort | Overall MAE / RMSE / signed |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fixed equation | 1,440 / 1,440 | 0% | 181.26 / 227.81 / +130.91 | 181.26 | 181.26 / 227.81 / +130.91 |
| ANES adaptive | 346 / 1,440 | 75.97% | 109.60 / 144.33 / +62.96 | 169.94 | 166.76 / 215.53 / +119.41 |
| Mean intake and endpoint slope | 332 / 1,440 | 76.94% | 104.51 / 140.36 / +51.33 | 160.07 | 168.45 / 217.22 / +120.90 |

![Mean absolute energy error by method and under additional intake bias](ANES_EVALUATION_MAE.svg)

| Comparison | ANES | Simple |
| --- | ---: | ---: |
| Wrong adjustment direction, among changed estimates with initial error >25 | 17 / 317 | 20 / 302 |
| False adjustment >25, among issued estimates with initial error ≤25 | 6 / 29 | 8 / 30 |
| Any increase in absolute error, among issued | 32 / 346 | 37 / 332 |
| Correctly classified stable traces | 295 / 480 | 274 / 480 |
| Correctly classified sustained trends | 192 / 192 | 192 / 192 |

ANES issued 81/96 stable traces, 72/96 with an isolated water spike, 65/96 irregular traces and 74/96 duplicate-observation traces. It issued 0/96 with a sustained water shift and none for either gain or loss. With 8% underreporting, it issued 54/96 and made 28 of those estimates worse. With 25% underreporting it issued none. The simple comparator has a lower issued-only MAE on a different cohort. The overall errors above are directly paired by trace.

### Rules and software checks

| Check | Result |
| --- | --- |
| Initial rules | 7/7 observed. 1,440 eligible and 768 expected declines. |
| Adaptive rules | 8/8 observed. The leading declines were initial screen (768), unstable weight (431), weight coverage (192) and inconsistent intake (183). |
| Macro recommendation rules | 4/6 observed in the corpus. Adult 720, training 360, strength goal 360 and screen declined 768. Separate tests cover missing context and infeasible splits. |
| Macro energy identity | 1,440/1,440 issued examples matched within 10⁻⁸ kcal. |
| Pattern detection | 7/7 designed cases passed. Below, above, within, mixed, sparse, label mismatch and implausible intake. |
| Safety and availability | 768/768 expected declines emitted no initial, adaptive or macro recommendation. |
| Readiness | Database replay checks duplicate dates count once, sparse readings fail and 24 valid days can meet Stage 2 readiness while Stage 3 still declines. Existing tests also cover stale confirmation and zero-energy days. |
| History and feedback | API tests cover immutable saved outputs, isolated accounts, concurrent save retries, feedback, deletion and migration rollback. |
| Hybrid integration | API and Flutter tests cover consent, owned snapshots, deletion, minimal provider context, quota and offline/failure responses. Fake contradictory text cannot update targets or recommendations. |

Median execution time was 0.352 ms per trace and p95 was 0.901 ms for the local equation, adaptive and macro pipeline in the recorded run. They exclude data generation, database, HTTP, Flutter and provider latency. Times vary across runs and machines. [Full machine-readable results](ANES_EVALUATION_RESULTS.json)

## One-factor sensitivity

Sensitivity uses the same held-out traces and leaves production code fixed. For window length, the window end stays aligned and the minimum span changes to seven days × (weeks − 1). The 5% relative adjustment cap remains in force when changing the absolute cap. Bias is additional and multiplicative across confirmed intake values, including already biased traces.

| Variation | Issued | Overall MAE | Issued estimates with worse error |
| --- | ---: | ---: | ---: |
| Default | 346 | 166.76 | 32 |
| 3 / 6 weeks | 153 / 444 | 174.21 / 163.41 | 12 / 41 |
| Stability 0.10% / 0.25% per week | 210 / 443 | 171.53 / 163.50 | 11 / 42 |
| Intake tolerance 10% / 20% | 275 / 376 | 171.45 / 165.38 | 31 / 37 |
| Minimum 2 / 5 weights per week | 407 / 281 | 164.13 / 169.92 | 32 / 32 |
| Absolute cap 50 / 150 kcal/day | 346 / 346 | 172.36 / 164.45 | 27 / 35 |
| Additional underreporting 5% / 10% / 20% | 280 / 170 / 21 | 174.41 / 183.87 / 182.72 | 91 / 117 / 21 |

The higher cap and wider gates improved the average in this constructed distribution while increasing some harmful adjustments. Another 10% underreporting made the overall MAE worse than the fixed equation. These are exploratory stress tests and provide no clinical basis for changing defaults.

## Scientific rationale, limitations and future research

Dynamic energy balance depends on energy stores, expenditure and time. Short-term scale changes reflect water and other fat-free mass. Self-reported intake can remain systematically biased even when every day is marked complete. The study magnitudes motivate stress cases and do not calibrate this generator. All ANES history durations, thresholds, caps, scoring tolerance and eligibility product guards are engineering choices. [Hall et al.](https://pubmed.ncbi.nlm.nih.gov/21872751/) · [Bhutani et al.](https://pubmed.ncbi.nlm.nih.gov/28676555/) · [Subar et al., OPEN](https://pubmed.ncbi.nlm.nih.gov/12835280/)

Adult reference distributions and exercise protein recommendations inform the macro bands. The energy-consistency check evaluates arithmetic, rather than individual adequacy, food quality or clinical response. [Health Canada DRI tables](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/reference-values-macronutrients.html) · [ISSN protein stand](https://pmc.ncbi.nlm.nih.gov/articles/PMC5477153/) · [Morton et al.](https://pubmed.ncbi.nlm.nih.gov/28698222/)

Threats to validity include the shared generator across splits, only six eligible templates, equal family weighting, assigned expenditure centers, artificial independent noise, simplified patterns of missingness, and a single aligned assessment date. The initial benchmark’s positive bias comes from the chosen profiles and reference values. Coverage and error rates cannot be generalized to an app population. Results provide no comparison with commercial systems. Future research could preregister eligibility and outcomes, collect consented longitudinal records with independent expenditure references such as doubly labeled water, and evaluate calibration, coverage and error by subgroup. Test hydration shifts, changing activity and correlated reporting errors with longer observed series and use external participants or sites for validation.

The benchmark uses synthetic data and fake LLM responses at zero provider cost. Software tests check that declined cases cannot supply actionable previews and that acceptance does not apply targets. A live provider could contradict the historical estimate or retain data after local deletion. Its explanations and retention are outside the measured outcomes.

## Reproduction

The final backend suite passed 245 tests with one upstream TestClient deprecation warning. The Stage 6 milestone check passed 244 backend and 19 focused Flutter tests. The full Stage 7 Flutter run included the same focused tests and is reported below. A second evaluation run reproduced every non-timing metric and the SVG exactly.

Run these commands from the repository’s backend directory with its development dependencies installed. The benchmark writes its JSON and SVG to a fresh scratch directory.

```powershell
python -m scripts.eval_anes
python -m scripts.eval_anes_stage7 --split development
$scratch = Join-Path $env:TEMP ('anes7-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $scratch | Out-Null
python -m scripts.eval_anes_stage7 --json (Join-Path $scratch 'ANES_EVALUATION_RESULTS.json') --svg (Join-Path $scratch 'ANES_EVALUATION_MAE.svg')
python -m pytest -q
```

From mobile with dependencies installed:

```powershell
flutter test --no-pub test/nutrition_preview_test.dart test/nutrition_history_test.dart test/bodyweight_history_test.dart test/ates_stage6_test.dart
flutter test --no-pub --reporter json
```

## Inherited Flutter failures

The full Flutter run reported 44 passes, one skip and the same 30 failed test names as Stage 6. The focused ANES and ATES tests passed. These inherited failures are tracked separately from the benchmark.

<details>
<summary>Failed test names</summary>

- Register -> 3-step onboarding -> Home Dashboard -> Profile -> Logout
- Welcome -> Continue as Guest enters shell without auth API calls and persists flag
- Food search, mine filter, detail view, and AR/EN name display work accurately
- Progress screen renders activity with missing days as 0, muscle volume chart, and 1RM inspector
- Home Dashboard shows retry state when server is unreachable
- Curved floating bottom nav bar, IronCoachRobotIcon, and softer radii render cleanly
- LogWorkoutScreen keeps Weight before Reps visually in both EN (LTR) and AR (RTL)
- Exercise search & filter works in EN and preserves LTR names in AR
- Guided walkthrough shows once after onboarding, steps through all 5 sections, and replays from Profile
- Mid-session 401 expires session gracefully and routes to Login with notice
- Home Dashboard updates reactively on meal log/delete, workout completion/delete, and profile/goal changes
- Meal logging validates quantity, displays backend-scaled nutrition without re-scaling, and updates 7-day chart & home
- AI Coach renders /advice & /chat with is_mock Demo badge, enforces 1000-char & 20-turn history caps, and localizes AR/EN
- Login screen Continue as Guest enters Guest Mode and persists across restart
- Profile avatar upload persists base64 in shared_preferences, displays on Home, and supports removal
- Arabic RTL mode preserves LTR exercise names and translates labels
- Custom meals: validation, create, persist across restart, log to diary, edit without altering history, delete, and RTL Arabic
- Profile hides Server Base URL until unlocked by 5 taps in EN and AR
- Settings shows placeholder Privacy Policy & Terms of Service, and Delete Account clears local account data while preserving unrelated settings
- AI Coach surfaces localized 429, 502, and 504 errors using backend detail
- Date navigation, meal deletion, and error/retry states work cleanly
- Guests can browse Exercises, Foods (EN/AR), and local 1RM/BMI calculators with offline server
- Nutrition food cards hide USDA badges, keep user badge, and fix active filter chip contrast
- Exercise detail renders metadata, instructions, 1RM chart, and log CTA
- Custom meal logging prevents duplicate submits while request is in flight
- AI Coach supports New Chat, Chat History switching, continuing, and deletion in EN and AR
- Restricted tabs/actions trigger Auth Gate Modal and AI Coach never fires requests
- 1RM calculator validates bounds and displays API result
- Arabic RTL Guest Mode, Profile/Settings badge, language toggle, and clean exit to Login
- Workout logging prefills last session, shows PR celebration, and supports deletion

</details>
