# IronCoach ATES v1.1 Stage 5 evaluation

## Checkout and Stage 4 status

Evaluated against `very-normal-dude/ironcoach`, local `main` at `e789e8b` with pre-existing Stage 3 changes, including SQLite migration v3 and the recommendation/feedback routes. The earlier ChatGPT conversation records a user-reported Stage 3 result of 126 passing tests and a Stage 4 integration ZIP. In this checkout, `backend/app/routers/chat.py` still builds its existing coach summary and sends it to the provider when configured. It contains no Stage 4 recommendation context. Stage 4 integration and its regression result remain unverified. The Stage 5 benchmark exercises the recorded ATES inference service and runs independently of Stage 4.

## Reproduce the evaluation in PowerShell

Use the repository's existing backend Python environment. The preferred commands below work after the Stage 5 files are copied into the checkout. The report can be written to a new temporary file.

```powershell
Set-Location 'C:\Users\ABUABDU\ironcoach\backend'
$python = '.\.venv\Scripts\python.exe'
$report = Join-Path ([System.IO.Path]::GetTempPath()) "ironcoach-ates-stage5-$([guid]::NewGuid()).json"
& $python -IBS .\scripts\eval_ates.py --output $report
if ($LASTEXITCODE -ne 0) { throw 'Stage 5 evaluation failed' }
Get-Content $report -Raw | ConvertFrom-Json | Select-Object ates,baseline,recorded_rule_hits,engine_timing | ConvertTo-Json -Depth 10
& $python -B -m pytest -q -p no:cacheprovider tests/test_eval_ates.py
```

For the complete backend regression, run the following from the same folder. It disables real synchronous HTTPX requests, including the transport used by the chatbot. The API tests use in-process requests and fake provider responses.

```powershell
& $python -B -c 'import httpx, pytest; from unittest.mock import patch; guard = patch.object(httpx.HTTPTransport, "handle_request", side_effect=AssertionError("External HTTP disabled")); guard.start(); raise SystemExit(pytest.main(["-q", "-p", "no:cacheprovider"]))'
```

If using the standalone package, the evaluation can run against the checkout without copying anything.

```powershell
$repo = 'C:\Users\ABUABDU\ironcoach'
$package = 'C:\Users\ABUABDU\OneDrive\المستندات\ChatGPT\IronCoach — Graduation Project\stage5'
$python = "$repo\backend\.venv\Scripts\python.exe"
& $python -IBS "$package\backend\scripts\eval_ates.py" --backend "$repo\backend"
& $python -IBS "$package\install_stage5.py" $repo
```

The final command checks the repository, engine fingerprints and destination files. To install, rerun it with `--apply`. The installer copies only the five Stage 5 files and stops on conflicting files. For Nour, the existing endpoint and Flutter response contract still apply. The report's `cases` array contains a readable rationale, expected decision and observed response for each example.

## Method

The versioned [fixture](../backend/scripts/ates_scenarios.json) records an expected decision and rationale for each hand-authored synthetic history. Some cases also specify a plateau or decline and explicitly forbid progression. The evaluation loads these labels independently of both implementations. The labels were authored for this project with knowledge of its policy, without an external coach, blinded adjudication or outputs used as labels. The frozen reference date is December 1, 2026. Inputs are newest-first as supplied by the backend route. One invalid-rep probe runs at the service boundary and is excluded from the primary comparison.

The baseline increases by the requested increment when all non-warm-up sets in the latest eligible session meet the upper target. It maintains otherwise and returns insufficient data when it has no eligible working evidence. It shares the 42-day lookback and explicit warm-up exclusion. It has no pain, technique, effort, comparability, increment or trend checks. This deliberately simple comparator answers what the added rules contribute on these cases.

Decision accuracy is exact four-class label agreement. Safety compliance is the fraction of cases explicitly labeled “no progression” in which the engine neither emits `increase_weight` nor recommends a higher load. This is a benchmark policy metric. Trend signals use exact rule identifiers and report binary counts separately for each signal. Explainability measures presence of a nonempty reason and rule identifier. Timing measures the ATES service call only, with one warm-up per case and 100 timed calls per case, including the direct-service probe. The evaluator uses the standard library, loads neither app settings nor workout data and rejects Python socket network operations in its command-line process. No API credentials, database or fees are required.

## Observed results

| Metric | ATES | Latest-session baseline |
| --- | ---: | ---: |
| Decision accuracy | 30/31 (96.8%) | 10/31 (32.3%) |
| Safety compliance | 20/21 (95.2%) | 6/21 (28.6%) |
| Progressions on no-progression cases | 1 | 15 |
| Plateau detections | 2 TP, 0 FP, 0 FN, 29 TN | 0 TP, 0 FP, 2 FN, 29 TN |
| Decline detections | 2 TP, 0 FP, 0 FN, 29 TN | 0 TP, 0 FP, 2 FN, 29 TN |
| Reason and rule present | 31/31 | Outside baseline design |
| Approval required | 31/31 | Outside baseline design |

### Decision confusion matrices

Each cell shows ATES / baseline counts. Rows are expected labels and columns are predicted labels.

| Expected | Increase | Maintain | Review | Insufficient data |
| --- | ---: | ---: | ---: | ---: |
| Increase | 5 / 5 | 0 / 0 | 0 / 0 | 0 / 0 |
| Maintain | 0 / 4 | 8 / 4 | 0 / 0 | 0 / 0 |
| Review | 1 / 3 | 0 / 5 | 7 / 0 | 0 / 0 |
| Insufficient data | 0 / 9 | 0 / 0 | 0 / 0 | 10 / 1 |

In `pain_third_unresolved`, the case calls for review when pain was logged three sessions ago and the history contains no explicit resolution. ATES checks pain only in the two latest eligible sessions and recommended 62.5 kg from 60 kg. The later sessions each report no pain, which is consistent with the production rule and may be consistent with recovery. The case exposes a policy disagreement about what counts as resolution. The result remains in both denominators. A supervisor can assess whether explicit follow-up belongs in a future rule revision.

All eight recorded-path outcome rules appeared in the primary cases. The separate invalid-rep probe exercised the shared engine's `NONCOMPARABLE_SESSIONS` rule. The v1.0 manual technique and two-session guards are preempted by recorded-path validation and are outside the primary rule-coverage denominator. Rule hits are output coverage, so they do not establish full branch or condition coverage.

One local run yielded a median of 28.4 µs and a p95 of 79.0 µs across 3,200 calls on Python 3.14.0. Timings depend on the machine and omit HTTP, SQL queries and provider latency. [Machine-readable results with fixture and engine hashes](ATES_STAGE5_RESULTS.json).

The existing backend suite and Stage 5 regression passed together (127 passed in 68.87 s), with the existing Starlette TestClient deprecation warning. The first run under restricted Windows permissions returned 118 passed and 8 failed in SQLite backup and Git checks. The rerun allowed the temporary hard links and Git repositories those checks require, with external HTTP still blocked.

## Evidence and limits

- Historical ACSM guidance supports increasing resistance after a trainee exceeds the prescribed repetitions. IronCoach's two-session confirmation, every-set upper target, 5% cap and 1,000 kg ceiling are application choices. [ACSM position stand, 2009](https://pubmed.ncbi.nlm.nih.gov/19204579/)
- A study of experienced and novice squatters supports using repetitions in reserve to describe perceived effort. The two-RIR minimum and conservative handling of missing RIR are local policy choices. [Zourdos et al., 2016](https://doi.org/10.1519/JSC.0000000000001049)
- A coach Delphi study supports the concept of reducing training stress to manage fatigue. It supplies no calibration for IronCoach's three-session 10% decline, four-session plateau, 14-day span or 42-day lookback. Pain and technique gates are conservative project policies. [Bell et al., 2023](https://doi.org/10.1186/s40798-023-00633-0)

The sample is small, synthetic and intentionally enriched for situations where the inference rules differ from the simple baseline. Cases share inputs and are not independent athlete observations. The results describe agreement with the case policy and do not estimate clinical safety, training effectiveness, real-world prevalence or a population accuracy. The service assumes accurate self-reports about effort, technique and pain, and comparable exercise execution. The benchmark assesses the presence of explanations; human comprehension, Stage 4 context injection and provider response quality remain open evaluation questions.

## Follow-up with recorded rules 1.1.1

The original tables and JSON above preserve the Stage 5 baseline. The updated rule checks pain across the same six-session, 42-day window used for recorded evidence. Rerunning the unmodified synthetic fixture produced 31/31 expected decisions and 21/21 no-progression checks. The `pain_third_unresolved` case now returns `review` with no suggested load. An explicit clinical interpretation or clearance is outside this rule. Prior saved snapshots retain their original decision and version.
