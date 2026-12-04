# ATES v1.1 Stage 6 verification

The checkout was on local `main` at `e789e8b50853533921830c9c670a4f36f2afb77f`, matching the GitHub default branch when checked. The worktree already contained local Stage 3 changes, the Stage 5 evaluation, and a modified Flutter lockfile. Stage 6 uses the contract in [OpenAPI](openapi.json) without requiring an endpoint, schema, or migration change.

## For Nour

- The workout logger's **Set feedback** control records optional RIR (0–10), working or warm-up classification, technique and pain per set. Active drafts retain these answers. Existing drafts and skipped answers have no implied values. Flutter omits unanswered fields from `POST /workouts`.
- From a signed-in exercise's detail screen, open **Training recommendations** using the insights icon. Enter current weight, available increment, target rep range and number of working sets. One explicit request saves one decision. Refresh and older-history requests only read saved records. After an uncertain save, refresh history before requesting another decision.
- The history displays the returned decision and reason, including possible plateau and declining performance when those rules fire. Accept and Reject record a final response. They do not update a workout or plan. The request input labels support English and Arabic. The reason is displayed as returned by the backend.
- Use **Ask the AI coach** on a saved result to discuss that snapshot. The backend checks ownership and sends the selected assessment to the configured provider. The panel retains the saved reason when the provider is unavailable. The integration passed fake-provider tests; live Gemini response quality remains unverified.
- Recorded rules 1.1.1 now return review for a pain flag within the same six-session, 42-day evidence window. The unchanged synthetic benchmark passed all 31 decision cases and 21 no-progression checks. The [Stage 5 report](ATES_STAGE5.md) preserves the original results and records the rerun.

## Android Studio emulator

Use a fresh development database and a disposable test account. The commands below generate a temporary local signing key without displaying or persisting it and disable the remote AI provider. The backend stays running in the first PowerShell window.

```powershell
Set-Location "$env:USERPROFILE\ironcoach\backend"
$env:SECRET_KEY = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
$db = Join-Path ([System.IO.Path]::GetTempPath()) "ironcoach-stage6-$([guid]::NewGuid()).db"
$env:DATABASE_URL = "sqlite:///$($db.Replace('\', '/'))"
$env:LLM_API_KEY = ''
$env:LLM_MODEL = ''
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

If Android reports a missing NDK, open **Tools → SDK Manager → SDK Tools → Show Package Details** and install **NDK (Side by side) 28.2.13676358**. [Android Studio NDK instructions](https://developer.android.com/studio/projects/install-ndk)

Open Android Studio **Device Manager**, start an Android Virtual Device, then run in a second PowerShell window. Use the Android device ID reported by `flutter devices` if yours differs.

```powershell
Set-Location "$env:USERPROFILE\ironcoach\mobile"
Invoke-RestMethod http://127.0.0.1:8000/health
flutter devices
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

1. On the Welcome screen, switch to **EN** if you want to follow the English labels below. Register with a disposable account, sign in and complete onboarding. Open **Workouts**, find **Barbell Bench Press - Medium Grip**, then open the logger. Use **Set feedback** on each row.
2. Save two workouts on distinct dates within the past 42 days, one today and one seven days ago. In each, log a 30 kg × 8 warm-up and three 60 kg × 10 working sets with RIR 2, good technique and no pain. Pause and reopen one draft before saving to verify the answers persisted. Complete each set before submitting.
3. On the exercise detail page, use the insights icon. Enter 60 kg current load, 2.5 kg increment, 6 minimum reps, 10 maximum reps and 3 working sets. Tap **Get and save recommendation**. Expect 62.5 kg and a reason.
4. Accept the first result and reject a second explicit recommendation. Reopen or refresh the history. Check both choices persist, refresh creates no new record, and workout history still shows 60 kg working sets.
5. For separate test data, try a single session for insufficient data, two recent sessions with a pain flag for review, or unset RIR on a working set for conservative handling. Stop the local backend and refresh to verify the error state, then restart it with the same test database and refresh again. Open **Ask the AI coach** on a saved result and submit a question. With the provider disabled, the panel should report that the coach is unavailable and continue to show the saved ATES reason.
6. Stop the debug app and the backend when done. The signing key and database settings belong to that PowerShell process. Use a fresh test database to repeat the scenarios from an empty history.

## Opt-in Flutter-to-backend test

With the isolated backend above running, open PowerShell in the repository's `mobile` directory and run:

```powershell
flutter test --dart-define=STAGE6_LIVE_API=true test/stage6_live_http_test.dart
```

This creates a disposable account in the local test database and exercises the real Flutter repositories over HTTP. The regular Flutter suite skips this test.

## Verification

- Backend regression with external HTTP blocked completed with **127 passed** and one existing Starlette TestClient deprecation warning.
- Live local HTTP smoke passed registration, sign-in, workout metadata round trip, 60 → 62.5 kg inference, accept and reject, history pagination and unchanged logged loads. A separate account verified insufficient data, recent pain review without a suggested load and provider-disabled coach demo.
- Android emulator health check returned HTTP 200 through `10.0.2.2:8000`.
- Final full Flutter run had **24 passing and 30 failing** tests. The unchanged baseline had **21 passing** and the same **30 failing** tests by name. All three focused Stage 6 checks and the separate opt-in HTTP test passed from the original checkout.
- The live OpenAPI document matched the five relevant routes and six schemas in the checked-in contract.
- Static analysis reported no issues in the changed Flutter files. Full-project analysis reported two existing unused imports and an existing style hint. The Flutter web build passed.
- The first Android build ran from a path with non-ASCII characters, which the Android Gradle plugin rejected. The build from the original checkout encountered an incomplete Android NDK, and Gradle successfully reinstalled 28.2.13676358.
- The offline Android build diagnostic could not resolve the uncached Android Gradle 8.5.1 dependencies for `flutter_secure_storage`. Maven Central requests timed out during online troubleshooting, and an isolated retry against the alternate official endpoint did not finish. An APK and the native emulator app journey remain unverified. The emulator health check and Flutter-to-backend test passed independently.

- Follow-up backend regression finished with 130 passing tests and the existing Starlette TestClient deprecation warning. The four focused Flutter checks passed, including the live repository test against the isolated backend.

- The follow-up Android build produced a native x86_64 debug APK from a temporary copy using the installed SDK 36.1, Visual Studio CMake/Ninja, and the matching cached Flutter engine binary. The repository build files kept their original settings. The normal SDK 36 download stalled.
- The APK installed on Pixel 7, rendered the native Welcome screen, and signed into the isolated backend. The emulator disconnected during the transition into the app. A complete native workout-to-recommendation walkthrough remains open.
- In the follow-up full Flutter run, 24 tests passed and the same 30 previously identified tests failed. The opt-in live test was skipped in that run and passed when explicitly enabled. Analysis passed for all four changed Flutter files.
- Native end-to-end testing passed on the Pixel 7 after switching the read-only emulator to software rendering with fewer resources. The native app used two seeded pain-free sessions to save a 62.5 kg recommendation from 60 kg, accepted it, refreshed history and opened its discussion with the provider disabled. The workout logger retained set feedback after reopening the draft and saved a 60 kg × 10 working set with RIR 2, good technique, and reported pain. The next assessment returned review with no proposed weight. Rejecting it preserved the prior accepted record in history.
- The emulator test used temporary build settings for the installed SDK 36.1 and CMake and the installed matching Flutter x86_64 engine. The normal repository build configuration was not altered.
- The provider-backed route was tested with an in-process fake transport. No live Gemini request was made.
