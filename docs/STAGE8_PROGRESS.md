# Stage 8 stabilization progress

Baseline: `40b67b913191be2eedcb1867ecb68f73b958c203` on `main`.

## 8.1 Flutter stabilization

The existing Stage 8.1 working tree is preserved. The workout test now checks the
API-provided 108.0 kg estimated 1RM on the record consumed by the workout summary.
The current summary presents the PR and its 6 × 90 kg set rather than the old
numeric 1RM banner. The calculator and progress journeys each exercise numeric
1RM display. The original distributed font files and license are preserved.
See [Stage 8.1](STAGE8_1.md) for the 30 original failures and their corrections.

After the 1RM correction, the default-concurrency Flutter run timed out in the
avatar test and caused follow-on harness errors. The full retry
(`flutter test --no-pub --concurrency=2`) passed 74 with one opt-in skip.
`flutter analyze --no-pub` reported zero issues. The backend baseline passed 249.
Local Flutter commit: `6d1fd16be063b5d5fff471a080da43be84e2b851`.
GitHub and available local checkouts exposed no overlapping frontend branch.
Nour's unpublished edits remain unverified.

Next: reproduce with the same Flutter settings during integration.

## 8.2 Static analysis and code quality

Source review found two previous unused imports and two equivalent null-aware
collection edits in the preserved Flutter cleanup. Dart analysis before this
request reported zero issues. The fresh analyzer run independently reported zero issues.
Starlette's TestClient is warning about its httpx fallback. The installed
Starlette advertises httpx2, but the project's FastAPI constraint also permits
older Starlette releases and the provider adapter still uses httpx. Retain the
warning pending compatibility verification across the supported environment.
Next: verify a future TestClient dependency update across supported versions.

## 8.3 Localization

Updated only `backend/data/exercises_ar.json` and `backend/data/foods_ar.json`
with five exercises and five food names across the Stage 8 localization passes. No source measurements or IDs
changed. The [coverage report](LOCALIZATION_REPORT.md) records 21/876 exercise
names, 94/3,738 exercise steps and 29/8,061 USDA names.
`python -m pytest -q -p no:cacheprovider -s tests/test_catalog_ar.py tests/test_foods_import.py`
passed 8 tests. A bilingual review, much of the catalog, and the complete native
screen inventory remain open. Next: review the new technique translations and
expand the keyed sidecars in validated batches.

## 8.4 Native Android

A read-only Pixel 7 emulator connected. Gradle rejected the non-ASCII Windows
checkout path. The ASCII-only scratch retry built and installed the debug APK.
Verified native Arabic-to-English switching, registration, four-step onboarding,
Home, exercise search and detail, Progress, Nutrition, and opening the ANES form.
The opt-in host Flutter HTTP integration check also passed. Physical Android
testing is unavailable. See the [Android report](END_TO_END_TEST_REPORT.md).
The signed-in session survived a force-stop and relaunch. The native ATES form opened. The first approval attempt hit a usage limit. Approval was available on resume, but the emulator never sent a recommendation POST. Next: repeat the native no-history journey on a working emulator or physical device and then verify the remaining logging and recommendation journeys.

## 8.5 Gemini and conversational AI

Live Gemini remains blocked by unconfirmed zero-cost credentials and model
availability. No live request or billing change was made. A scratch smoke test
passed English and Arabic provider-disabled chat. The full backend suite
included fake-provider consent, ownership, snapshot and failure tests.
See [ANES discussion scope](ANES_STAGE6.md).
Next: confirm a suitable zero-cost provider setup before a live synthetic probe.

## 8.6 Security, privacy and database

Added UTF-8 bcrypt byte-limit guards and required JWT expiration. The new
regressions are in `backend/tests/test_api.py` and `backend/tests/test_jwt_config.py`.
The corresponding production edits are in auth and security only.
The final backend run with both sidecars passed 251 tests with the existing
TestClient warning. Eight focused catalog/import tests also passed.
The generated OpenAPI schema matched the committed document exactly
(46 paths, 58 method/path combinations). Fresh isolated SQLite initialization,
integrity and relationship checks, registration and login passed. The
[security review](SECURITY_REVIEW.md) documents public deployment and backup
limitations. Next: resolve deployment policy separately before Internet exposure.

## 8.7 Integration and release preparation

Prepared [release readiness](RELEASE_READINESS.md), [Nour handoff](NOUR_HANDOFF.md)
and [demo guide](DEMO_GUIDE.md). The scratch backend imported 876 exercises and
8,061 foods and passed the health, Arabic search, auth and mock chat smoke.
The new loopback-only nutrition demo seeder returned STABLE_WEIGHT_ESTIMATE
for October 26 through November 22, 2026 on an isolated synthetic account.
A clean install of the existing requirements passed pip check. The x86_64 release-mode APK (24.7 MB) built in the ASCII-only scratch copy with the existing debug signing configuration. Native journey coverage and unpublished frontend integration remain open.
Next: finish Android verification on a reliable emulator or physical device. Review Nour’s unpublished edits when shared. Publication needs explicit approval.

## Verified local commits

- `6d1fd16be063b5d5fff471a080da43be84e2b851` — Flutter stabilization and analysis cleanup.
- `b4bdecc45614300d00215dec2ed94cad01f85c8b` — Exercise and food localization additions and coverage report.
- `393ac925833d825c7e644a6ced054b58c4c01c17` — Defensive authentication fixes, regressions and security report.

The remaining integration documentation and demo seeder are local working-tree changes.

## Exact changed paths

Against the baseline, including local working-tree files.

```text
README.md
backend/README.md
backend/app/routers/auth.py
backend/app/security.py
backend/data/exercises_ar.json
backend/data/foods_ar.json
backend/scripts/seed_demo_nutrition.py
backend/tests/test_api.py
backend/tests/test_jwt_config.py
docs/AI_CONTEXT.md
docs/DEMO_GUIDE.md
docs/END_TO_END_TEST_REPORT.md
docs/LOCALIZATION_REPORT.md
docs/NOUR_HANDOFF.md
docs/RELEASE_READINESS.md
docs/SECURITY_REVIEW.md
docs/STAGE8_1.md
docs/STAGE8_PROGRESS.md
mobile/assets/fonts/IBMPlexSansArabic-Bold.ttf
mobile/assets/fonts/IBMPlexSansArabic-Medium.ttf
mobile/assets/fonts/IBMPlexSansArabic-Regular.ttf
mobile/assets/fonts/IBMPlexSansArabic-SemiBold.ttf
mobile/assets/fonts/OFL.txt
mobile/lib/features/home/presentation/home_screen.dart
mobile/lib/features/home/presentation/home_walkthrough_overlay.dart
mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart
mobile/lib/features/workouts/presentation/muscle_map_painter.dart
mobile/lib/main.dart
mobile/pubspec.lock
mobile/pubspec.yaml
mobile/test/ates_stage6_test.dart
mobile/test/guest_mode_test.dart
mobile/test/phase2_flow_test.dart
mobile/test/phase3_workouts_test.dart
mobile/test/phase4_nutrition_test.dart
mobile/test/phase5_progress_coach_test.dart
mobile/test/phase6_polish_test.dart
mobile/test/phase7a_visual_chat_test.dart
mobile/test/support/pump_app.dart
mobile/test/task1_auth_account_test.dart
mobile/test/task2_dashboard_custom_meals_test.dart
```

## Resume checkpoint

Added the keyed Arabic names and eight steps for Dumbbell Bicep Curl and Dumbbell Lunges. Focused catalog/import tests passed 8. The Nour handoff now requests the unpublished patch and its base commit. The request was posted from Madean’s GitHub account in [GitHub issue #1](https://github.com/very-normal-dude/ironcoach/issues/1). The patch is pending.

- Retried native ATES after approval became available. No request reached the
  API. The first emulator lost UI automation and a second read-only emulator
  failed to boot. A separate disposable HTTP request verified the no-history
  decision and null proposed weight. See [the integration report](END_TO_END_TEST_REPORT.md).
- No Gemini credentials were found in the session environment or a backend
  local env file. Live English and Arabic requests, quota, timeout and
  provider-failure checks remain blocked. No external provider calls were made.
- The [release review](RELEASE_READINESS.md) records signing, deployment,
  backup retention and provider gates. The 48 focused backend checks passed.

- The Flutter regression preceding the ATES copy fix passed 74, with one opt-in HTTP test
  skipped. Flutter analysis reported zero issues.
- The additional loopback ANES check reached meal and bodyweight logging,
  adaptive preview, recommendation save and feedback, and English
  provider-disabled discussion. Native completion remains pending.

- Source review found that the native ATES card localized the decision title
  but displayed the backend's English reason in Arabic. The Flutter card now
  translates the recorded-evidence explanation using the stable rule code.
  This changes presentation only.

- Final verification passed 75 Flutter tests with one existing opt-in skip
  at concurrency two. Flutter analysis found zero issues. The backend passed
  251 tests in a temporary Python virtual environment with one existing
  Starlette warning. Earlier backend retries exposed an injected Git
  configuration error and an inactive virtual environment. Both were
  resolved by adjusting the test environment.
- Git whitespace checks passed. OpenAPI and the deterministic intelligence
  services match the Stage 7.1 baseline.

## Stage 9 continuation

Stage 9 used the tree now represented by `393ac925833d825c7e644a6ced054b58c4c01c17`,
three commits ahead of the published baseline. The existing eight modified
and six untracked files were preserved. ADB found no physical device. The
already-running secondary Pixel 7 AVD reported Android 17 (API 37), x86-64,
1080 × 2400 and a readable UI. A device-originated HTTP health request
returned 200 over ADB reverse to a fresh loopback-only backend on port 8009.
The backend was seeded with separate synthetic ATES and ANES accounts.
See the [Stage 9 integration record](END_TO_END_TEST_REPORT.md#stage-9-native-integration).

[GitHub issue #1](https://github.com/very-normal-dude/ironcoach/issues/1) had no
comments, and the sole published branch was `main`. Nour still needs to provide
the base commit and a reviewable patch or a branch we have permission to read,
including untracked frontend additions. No merge was attempted.

Stage 9 rebuilt the debug APK with the latest Arabic ATES explanation fix and
installed it on an emulator. Native onboarding, language switching, exercise
instructions, workout creation and history, food logging and bodyweight sync
passed. The no-history ATES decision and provider-disabled discussion passed
in English. The emulator disconnected during session restoration. A single
lower-resource recovery booted but again lost stable UI access, leaving the
remaining native checks open.

## Proposed stabilization checkpoint

The checkpoint branch preserves the three commits above as ancestors and
adds one commit, `Record stabilization checkpoint and prepare physical
Android testing`, containing exactly the
14 paths below. The cumulative branch diff against the last published commit
is the 41-path inventory in [Exact changed paths](#exact-changed-paths).

```text
README.md
backend/README.md
backend/data/exercises_ar.json
backend/scripts/seed_demo_nutrition.py
docs/AI_CONTEXT.md
docs/DEMO_GUIDE.md
docs/END_TO_END_TEST_REPORT.md
docs/LOCALIZATION_REPORT.md
docs/NOUR_HANDOFF.md
docs/RELEASE_READINESS.md
docs/SECURITY_REVIEW.md
docs/STAGE8_PROGRESS.md
mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart
mobile/test/ates_stage6_test.dart
```

The candidate review covered all three commit trees and the working-tree
versions of the 41 paths. There were no credential-token or private-key
pattern matches and no candidate database, APK, cache or generated build
file. The four expected binaries are the bundled IBM Plex Sans Arabic fonts.
Email addresses flagged in Flutter source are existing test fixture strings.
The three unpublished commits were rewritten to use the GitHub noreply
address for both author and committer. The rewrite preserved their trees,
messages, names and order.

The cumulative whitespace check flags a trailing space on line 21 of the
bundled upstream font license. Preserve its bytes. The local working-tree
patch and staged whitespace checks have no such finding.

Generated OpenAPI matches the published schema across 46 paths and 58 HTTP
operations. The deterministic ATES and ANES implementation matches the
published baseline. The [physical follow-up](END_TO_END_TEST_REPORT.md#physical-android-follow-up)
contains the setup and seven pending native scenarios.

The backend suite passed 251 tests with the existing Starlette TestClient
warning. The guide's seed snippet also executed against a disposable test
database, creating the no-history and eligible ATES accounts and the ANES
evidence window. These are backend checks. ADB found only the existing
emulators, so none of the seven physical checks ran.

The full Flutter suite at concurrency two reported 74 passes, one failure
and one opt-in skip on the first attempt. The structured rerun with the
same concurrency passed 75 tests with one opt-in skip. The initial failure
did not recur and its cause remains unconfirmed. Flutter static analysis
reported zero issues.
