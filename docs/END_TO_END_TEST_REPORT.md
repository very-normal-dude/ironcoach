# Android end-to-end verification

The installed Pixel 7 AVD booted read-only and without snapshots as
`emulator-5554`. No physical device was available. The first debug build was
blocked by the non-ASCII Windows checkout path. The same source built from
an ASCII-only disposable folder with
`flutter build apk --debug --no-pub --target-platform android-x64 --dart-define=API_BASE_URL=http://10.0.2.2:8000`.
ADB reported a successful install.

| Current-build journey | Observed result |
| --- | --- |
| App startup | Arabic Welcome rendered with the bundled font. Captured the actual screen as `stage8-evidence/android-welcome.png` outside the repository. |
| Language | Switched to English on the native Welcome screen and observed English controls and LTR positioning. |
| Authentication and onboarding | Native registration against the disposable backend succeeded. Completed name, goal, experience and body metrics. The personalized Home and tour rendered. |
| Session restart | After stopping and relaunching the app, the synthetic account returned to signed-in Home. |
| Workout catalog | Opened Workouts, searched for Pullups and opened the result. The detail screen showed exercise metadata, muscles and instructions. |
| Progress and Nutrition | Both tabs rendered account-specific empty data. Opened and captured the native ANES maintenance and eligibility form as `stage8-evidence/android-anes-form.png` outside the repository. |
| Native ATES | Opened the recommendation form for Barbell Bench Press - Medium Grip. Runner approval was available on resume. Entered valid inputs and attempted submission twice, then retried with the keyboard dismissed. The screen still showed an empty recommendation list and the disposable backend received no POST. |
| Release-mode build | Built an x86_64 APK (24.7 MB) in the ASCII-only disposable folder. The project still uses its debug signing config for release mode. |
| Flutter repository integration | `flutter test --no-pub --dart-define=STAGE6_LIVE_API=true test/stage6_live_http_test.dart` passed against the isolated HTTP backend. This is host-side Flutter repository verification. |

Full native workout logging, ATES recommendation flows, meal edits, the completed
ANES recommendation journey, account switching, network interruptions and
physical-device coverage remain pending. The [demo guide](DEMO_GUIDE.md) contains
the manual routes. [Stage 6](ATES_STAGE6.md) records historical native ATES
evidence for its own build.

## Resume evidence

- The first emulator stopped returning a UI automation root. A force-stop and
  relaunch left a black screen. A second read-only emulator failed to boot.
  Evidence outside the repository includes `stage8-evidence/android-ates-no-history-en.png`,
  `stage8-evidence/android-ates-keyboard-en.png` and
  `stage8-evidence/android-resume-after-relaunch.png`.
- An independent loopback HTTP check used a fresh synthetic account with an
  empty workout list. POST to `/intelligence/training/44/recommendations`
  returned HTTP 201, decision `insufficient_data`, a null proposed weight, and
  the reason “Log two comparable sessions with complete working-set feedback.”
- The native response screen, English and Arabic result copy, recommendation
  acceptance and rejection, meal logging, bodyweight sync, ANES save and
  feedback, and provider-disabled discussion still need native execution.

- A second synthetic account used the demo seeder over loopback. Backend logs
  confirmed successful meal and bodyweight writes, adaptive previews,
  recommendation save and feedback, and an English provider-disabled discussion
  response. These calls were made directly to the API. The Arabic discussion
  was covered by the earlier provider-disabled smoke test.

## Stage 9 native integration

The Samsung S24 FE did not appear in ADB. Two emulator instances were already
booted. Testing selected the second Pixel 7 instance, `emulator-5556`, which
reported Android 17 / API 37, x86-64 and 1080 × 2400. It had no IronCoach
installation before the test. The loopback server used a fresh disposable SQLite
database and disabled provider credentials. ADB reverse connected device
`127.0.0.1:8009` to host `127.0.0.1:8009`. A device-shell health request returned
HTTP 200 and `{"status":"ok"}`. Synthetic ATES workout and ANES nutrition history
were seeded independently of the UI for the eligible scenarios.

The x86-64 debug build included the Stage 8 Arabic ATES explanation fix and
used `--dart-define=API_BASE_URL=http://127.0.0.1:8009`. Gradle built the
83,325,446-byte APK with SHA-256
`1a10707773a91fc0f4b7e875b39cdd4968491532e0df16d76951d6930d4a67e8`.
ADB installed it successfully. The emulator initially displayed a System UI
timeout, then recovered after choosing Wait. Later it disconnected during
the app restart check. The other existing emulator returned no UI root.

The one recovery attempt used `emulator-5558`, a read-only Pixel 7 with software
rendering, two cores and 2,048 MB of RAM. It booted and installed the same APK,
but showed another System UI timeout. Its Arabic sign-in screen rendered and
rejected malformed text from the test driver. Subsequent attempts lost the UI
root and returned to the launcher. No further emulator boots were attempted.

| Journey | Stage 9 native result | Evidence |
| --- | --- | --- |
| 1. Registration and onboarding | Passed | A new synthetic account completed all four steps and reached personalized Home. |
| 2. Login and session restoration | Blocked | Registration signed in successfully. The process restart showed the Flutter splash before ADB disconnected. Separate sign-in on the recovery instance did not complete. |
| 3. English and Arabic switching | Passed | Arabic Welcome switched to English and left-to-right layout. The recovery instance also rendered Arabic Sign In. |
| 4. Exercise search and instructions | Passed | The Barbell Bench Press - Medium Grip search opened the matching exercise and showed its instructions. |
| 5. Workout creation and set logging | Passed | Saved one completed 60 kg × 10 set and observed the 600 kg workout summary. |
| 6. Workout history | Passed | History displayed the new workout and its recorded set. |
| 7. ATES insufficient-history refusal | Passed in English. Arabic verification blocked. | Before logging workouts, native submission returned HTTP 201 and displayed the insufficient-workout-data explanation without a proposed weight. |
| 8. ATES eligible recommendation | Blocked | A separate synthetic account had two qualifying sessions. Its native assessment could not be reached. |
| 9. Food search and meal logging | Passed | Searched for kale and saved 100 g of raw kale as lunch. The diary showed 35 kcal. |
| 10. Bodyweight capture and synchronization | Passed | Saved 75 kg in Progress. The backend returned HTTP 200 for the native sync import and readback retained the dated entry. |
| 11. ANES adaptive preview | Blocked | The fixture produced an eligible HTTP preview. The seeded account did not reach the native preview. |
| 12. Save, accept, reject and delete nutrition recommendations | Blocked | The native screen could not be reached after emulator recovery. |
| 13. English and Arabic AI discussion with provider disabled | Passed in English. Arabic verification blocked. | Native ATES discussion showed “The AI coach is unavailable” and preserved the saved explanation. |
| 14. Backend unavailable and offline behavior | Not attempted | The emulator failed before connectivity could be intentionally interrupted and restored. |

Screenshots are in `stage9-evidence/` outside the repository. Key results are
`04-onboarding-home.png`, `05-exercise-detail.png`, `06-ates-no-history-en.png`,
`07-ates-provider-en.png`, `10-workout-saved.png`, `12-workout-history.png`,
`13-meal-logged.png` and `14-bodyweight.png`. Backend readback independently
confirmed the completed set, meal, dated weight and saved ATES refusal.

Separate direct HTTP checks returned a 62.5 kg eligible ATES proposal from
60 kg. The synthetic ANES account returned `STABLE_WEIGHT_ESTIMATE`, saved
two independent previews, accepted one and rejected the other, then deleted
both and verified their absence. Provider-disabled nutrition discussion returned
marked mock responses over HTTP in English and Arabic. These checks supplement
the native run.

A combined ARM64 and x86-64 debug build also succeeded after an initial Flutter
engine download failed with a TLS handshake error and Gradle retried. It was
135,770,875 bytes with SHA-256
`4f8be3fcb50f399d87a6c3af8b524a33a504035012f7a1e857ec55974f76a338`.
The combined APK was built for the same forwarded debug port and was not
installed on physical hardware.

For the Samsung rerun, use the combined debug APK after ADB lists the phone
as authorized. Set up `adb -s <device> reverse tcp:8009 tcp:8009` and confirm
the disposable host backend is listening on port 8009 before opening the app.
The APK's loopback address depends on this forwarding rule.

The focused Flutter command
`flutter test --no-pub --concurrency=2 --reporter expanded test/ates_stage6_test.dart test/nutrition_preview_test.dart`
passed all 14 tests. It includes the bilingual ATES explanation and nutrition
preview and lifecycle coverage. Git whitespace checks passed. OpenAPI and the
deterministic ATES and ANES services matched the Stage 7.1 baseline.

## Physical Android follow-up

1. On the Samsung, open **Settings → About phone → Software information**.
   Tap **Build number** seven times and enter the phone PIN if prompted.
2. Open **Settings → Developer options** and enable **USB debugging**.
   Unlock the phone and connect it to the PC with a USB data cable. Tap
   **Allow** on the phone's USB debugging prompt for this PC.
3. Open Windows PowerShell in the IronCoach repository and run the following.
   Choose the phone's serial from
   the first column and verify its status is `device`. An entry beginning
   with `emulator-` is an emulator. If the phone is `unauthorized`, check
   its authorization prompt. If it is absent, try a different data cable or
   port and select **File transfer** in the USB notification.

```powershell
$adb = Join-Path $env:LOCALAPPDATA 'Android/Sdk/platform-tools/adb.exe'
& $adb devices -l
$device = Read-Host 'Paste the physical phone serial'
& $adb -s $device shell getprop ro.product.model
```

[Samsung Developer options](https://developer.samsung.com/health/data/guide/phone-developer-options.html)
and [Android USB debugging](https://developer.android.com/studio/debug/dev-options)
describe these settings. Turn USB debugging off again when testing ends.

### Start a fresh backend

In another PowerShell window opened in the repository's `backend` directory,
use the project's Python environment and run the following. If port 8009 is
occupied, identify and stop the previous disposable server before proceeding.
Leave unrelated services running. Keep this window open.

```powershell
if (Get-NetTCPConnection -LocalPort 8009 -State Listen -ErrorAction SilentlyContinue) {
    throw 'Port 8009 is in use. Identify the existing test backend first.'
}
$demoDb = Join-Path ([System.IO.Path]::GetTempPath()) ('ironcoach-phone-' + [guid]::NewGuid().ToString('N') + '.db')
$env:DATABASE_URL = 'sqlite:///' + $demoDb.Replace([char]92, [char]47)
$env:SECRET_KEY = python -c "import secrets; print(secrets.token_hex(32))"
$env:LLM_API_KEY = ''
$env:LLM_BASE_URL = ''
$env:LLM_MODEL = ''
python -m uvicorn app.main:app --host 127.0.0.1 --port 8009
```

### Install and launch the debug APK

Return to the first PowerShell window. ADB reverse maps the phone's
`127.0.0.1:8009` to the PC over USB. Keep the cable connected.

```powershell
Invoke-RestMethod http://127.0.0.1:8009/health
& $adb -s $device reverse tcp:8009 tcp:8009
& $adb -s $device reverse --list
$apk = (Resolve-Path '../stage9-evidence/ironcoach-physical-debug.apk').Path
$expected = '4F8BE3FCB50F399D87A6C3AF8B524A33A504035012F7A1E857EC55974F76A338'
if ((Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash -ne $expected) {
    throw 'Unexpected APK checksum.'
}
& $adb -s $device install -r $apk
if ($LASTEXITCODE -ne 0) { throw 'APK installation failed. Keep existing app data.' }
& $adb -s $device shell am start -n com.ironcoach.iron_coach/.MainActivity
```

The health response should be `{"status":"ok"}`. If IronCoach already contains
real data or Android reports a signing mismatch, use an isolated device or
profile. If the temporary APK expires, rebuild from an ASCII-only disposable
copy with cached dependencies and
`flutter build apk --debug --no-pub --target-platform android-arm64,android-x64 --dart-define=API_BASE_URL=http://127.0.0.1:8009`.
Record the new checksum.

### Seed only the data the unfinished scenarios need

In a third PowerShell window opened in `backend`, run this once against the
fresh server. Choose a new password for the synthetic accounts when prompted.

```powershell
@'
from datetime import date, timedelta
from getpass import getpass

import httpx
from scripts.seed_demo_nutrition import seed

password = getpass("Disposable password (8 to 64 ASCII characters): ")
if not password.isascii() or not 8 <= len(password) <= 64:
    raise SystemExit("Use 8 to 64 ASCII characters.")
with httpx.Client(base_url="http://127.0.0.1:8009", timeout=20) as client:
    def request(method, path, **kwargs):
        response = client.request(method, path, **kwargs)
        response.raise_for_status()
        return response.json()

    for purpose in ("empty", "ates"):
        client.headers.pop("Authorization", None)
        email = f"ironcoach-phone-{purpose}@example.com"
        request("POST", "/auth/register", json={"email": email, "password": password})
        session = request("POST", "/auth/login", data={"username": email, "password": password})
        client.headers["Authorization"] = "Bearer " + session["access_token"]
        request("PATCH", "/auth/me", json={"display_name": "Phone Demo", "age": 30,
                                          "height_cm": 170, "weight_kg": 70, "goal": "maintain"})
    rows = request("GET", "/exercises", params={"q": "Barbell Bench Press - Medium Grip"})
    exercise_id = next(row["id"] for row in rows if row["name"] == "Barbell Bench Press - Medium Grip")
    work = {"exercise_id": exercise_id, "weight_kg": 60, "reps": 10, "rir": 2,
            "set_type": "working", "technique_ok": True, "pain_reported": False}
    for days in (7, 0):
        day = (date.today() - timedelta(days=days)).isoformat()
        request("POST", "/workouts", json={"date": day, "sets": [work, work, work]})
    client.headers.pop("Authorization", None)
    start, end = seed(client, "ironcoach-phone-anes@example.com", password, date.today())
    print(f"Synthetic ANES evidence: {start} through {end}")
'@ | python -
```

### Finish the seven native checks

| Journey | Phone action and expected evidence |
| --- | --- |
| Login and session restoration | Sign in as `ironcoach-phone-empty@example.com` and verify authenticated Home. Run `& $adb -s $device shell am force-stop com.ironcoach.iron_coach`, then repeat the launch command. Home should restore without asking for credentials. |
| Arabic ATES insufficient history | Set Arabic. Under Workouts → Exercises, open Barbell Bench Press - Medium Grip and tap the training recommendations icon. Enter 60 kg, 2.5 kg, 6 minimum reps, 10 maximum reps and 3 working sets. Look for **بيانات التمرين غير كافية**, the Arabic reason about two comparable sessions with complete working-set feedback, and no proposed load. |
| Eligible ATES | Sign in as `ironcoach-phone-ates@example.com`. Open the same exercise and submit the same settings. Verify it proposes **62.5 kg** from **60 kg** using the seeded history. |
| ANES adaptive preview | Sign in as `ironcoach-phone-anes@example.com`. Open Nutrition → Maintenance calorie preview. Use age 30, height 170 cm, weight 70 kg, female equation category, inactive activity, negative eligibility screening answers and stable activity. Open the adaptive preview and verify separate equation and adaptive values with historical evidence. |
| Nutrition recommendation lifecycle | Save the adaptive preview and accept it from Saved nutrition previews. Generate and save a separate preview, reject it, then delete both test previews. Refresh and verify both have disappeared. |
| Arabic provider-disabled discussion | On the Arabic ATES result, tap Ask the AI coach and send a short Arabic question. Verify a localized unavailable message and that the saved decision remains visible. |
| Backend unavailable and disconnected recovery | On an authenticated history screen, stop the test backend with Ctrl+C and refresh. Record the error. Restart only the Uvicorn command in the same window and verify refresh recovers. With the backend still running, remove the phone's forwarding rule using `& $adb -s $device reverse --remove tcp:8009`, refresh, restore the rule and refresh again. Airplane mode alone can leave USB forwarding active. |

Record each result as **Passed**, **Failed**, **Blocked** or **Not attempted**,
with the observed screen and whether the backend received the expected request.
Capture synthetic app screens without passwords, tokens, device serials or
personal notifications. Keep APKs and screenshots outside Git.

The APK copy in the sibling evidence folder was verified against the recorded
SHA-256 and contains both ARM64 and x86-64 Flutter libraries. The follow-up
ADB inventory showed only the two previously running emulator instances.
Physical installation and all seven pending native checks remain open.
