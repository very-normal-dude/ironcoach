# Graduation demonstration guide

Use the [backend setup](../backend/README.md) and [mobile setup](../mobile/README.md).
Use a fresh disposable SQLite database, a new signing key, synthetic accounts
at example.com, and an isolated server. Keep LLM credentials blank for the
provider-independent demo. Never reuse a real account or database.

From the backend directory after installing requirements in a virtual environment,
use one PowerShell session for the isolated server:

```powershell
$demoDb = Join-Path $env:TEMP ('ironcoach-demo-' + [guid]::NewGuid().ToString('N') + '.db')
$env:DATABASE_URL = 'sqlite:///' + $demoDb.Replace([char]92, [char]47)
$env:SECRET_KEY = python -c "import secrets; print(secrets.token_hex(32))"
$env:LLM_API_KEY = ''
$env:LLM_MODEL = ''
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Check `http://127.0.0.1:8000/health`. Use `10.0.2.2:8000` from the emulator.
The first startup initializes the database and imports the bundled catalogs.
From mobile run `flutter pub get`, then
`flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000`.
Use an isolated device profile and debug install. On Windows, build from an ASCII-only checkout path if Android Gradle rejects the workspace path.

1. Register, finish onboarding, sign out and sign back in. Repeat with a second
   synthetic account to check history separation.
2. Search for a workout exercise and read its steps. Save working and warm-up
   sets, RIR and technique notes. Show history, progress and the workout summary.
3. Request an ATES decision with insufficient history. Add matching qualifying
   sessions as described in [ATES fixtures](ATES_STAGE6.md), then demonstrate
   progression and the review outcome when a recorded set reports pain. Show the
   explanation, save, accept or reject, and verify history.
4. Search the food catalog, log a measured portion, check totals, correct or
   delete the entry, and demonstrate dated weight and intake confirmation.
5. Run the ANES initial preview with eligible and refusal examples. For the
   adaptive and macro demonstrations, run
   `python -m scripts.seed_demo_nutrition --disposable` from the backend directory
   while the disposable loopback server is running. Use the generated account
   email and the synthetic password you entered. In the preview use age 30,
   height 170 cm, weight 70 kg, female equation category, inactive activity,
   negative screening answers, and stable activity.
   These synthetic fixtures model weeks of evidence and are not user data.
   Save a preview, demonstrate feedback and deletion, and compare the selected
   target before and after the recommendation.
6. Switch to Arabic. Demonstrate Arabic entry and search using one of the
   [translated records](LOCALIZATION_REPORT.md) and show the English fallback.
7. Open Coach in both languages with provider credentials blank. Show the
   marked demo response and repeat an ATES or ANES decision to demonstrate
   that the expert systems still operate.

Capture screenshots and test outcomes from the actual run. Live provider and
physical device claims require separate evidence.
