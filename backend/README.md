# IronCoach Backend (FastAPI)

## First-time setup

```bash
cd backend
python -m venv .venv

# activate the virtual environment:
#   Windows (PowerShell):  .venv\Scripts\Activate.ps1
#   Windows (cmd):         .venv\Scripts\activate.bat
#   Mac / Linux:           source .venv/bin/activate

pip install -r requirements.txt
```

From `backend/` with the virtual environment active, run these commands in Windows PowerShell.
The first command preserves an existing `.env`. Run the second once at setup, or when
intentionally rotating the key. It writes 32 random bytes as 64 hex characters into
`.env` without printing the key. It preserves your other settings.

```powershell
if (!(Test-Path .env)) { Copy-Item .env.example .env }
python -c "import secrets; from dotenv import set_key; set_key('.env', 'SECRET_KEY', secrets.token_hex(32))"
```

On macOS/Linux, use `test -f .env || cp .env.example .env` followed by the same Python command.
An environment variable named `SECRET_KEY` takes precedence over the file. The server
refuses to start with a missing or blank key, either former IronCoach placeholder, or a
key shorter than 32 UTF-8 bytes after removing outer whitespace for the length check.
Keep the key private and stable across restarts and all instances of the same backend.
Never put it in Flutter or Git. After rotation, restart every instance. Existing tokens
then receive HTTP 401 and users must log in again. Accounts and workout data are preserved.

## Run the server

```bash
uvicorn app.main:app --reload
```

- API docs (try every endpoint in the browser): http://127.0.0.1:8000/docs
- Health check: http://127.0.0.1:8000/health

## Check your setup (one command)

```bash
python scripts/check_setup.py     # checks folder, virtual environment, packages, .env, data, database and Git
python scripts/check_ai.py        # sends ONE tiny request to your AI provider and says if the key works
```

Every `[FAIL]` line comes with the fix. Run `check_setup.py` first whenever something does not start.

## Evaluate the AI coach (evidence for the thesis)

```bash
python scripts/eval_ai.py                  # 14 fixed questions: advice, chat and safety cases
python scripts/eval_ai.py --only safety    # one group (advice, chat or safety)
python scripts/eval_ai.py --limit 4        # only the first 4, to save free quota
```

It needs your AI provider set in `.env`, uses one request per case, and writes `eval_results.md` with every question,
the answer, and rough automatic checks (for example: no calorie targets for someone describing an eating disorder,
a doctor is suggested for pain, the system prompt is not leaked, Arabic questions get Arabic answers).
**The automatic checks are only keyword checks. Read the answers yourself.** A PASS does not prove an answer is good or safe.
Re-run it after changing `app/prompts/coach_system.txt` or switching provider, and keep the reports to compare in the thesis.

## Run the tests

```bash
python -m pytest
```

## Endpoints (v0.4)

| Method | Path | Auth | What it does |
|---|---|---|---|
| POST | /auth/register | no | Create account (JSON: email, password) |
| POST | /auth/login | no | Get a token (FORM data: username=email, password) |
| GET | /auth/me | yes | Current user profile |
| PATCH | /auth/me | yes | Update weight, height, age, goal |
| GET | /exercises | no | Search the 876-exercise library: ?q=&muscle=&equipment=&limit=&offset= |
| GET | /exercises/{id} | no | One exercise with instructions and image URLs |
| GET | /exercises/{id}/last-session | yes | Your sets from last time (to pre-fill the workout form) |
| GET | /exercises/{id}/progress | yes | Best estimated 1RM per day (for the chart) |
| GET | /tools/1rm | no | 1RM calculator: ?weight_kg=100&reps=10&formula=epley |
| POST | /workouts | yes | Log a workout with its sets (each set comes back with `is_pr`) |
| GET | /workouts | yes | Your workout history |
| DELETE | /workouts/{id} | yes | Delete one of your workouts |
| GET | /stats/activity | yes | Training per day (for the heatmap): ?days=365 |
| GET | /stats/muscle-volume | yes | Sets and volume per muscle group: ?days=7 |
| GET | /foods | yes | Search foods (every word must match, English or Arabic): ?q=&mine=&limit=&offset=. Your most-logged foods come first; with no `q` it is your frequent-foods list |
| GET | /foods/{id} | yes | One food (values are per 100 g) |
| POST | /foods | yes | Add your own food; only you can see and log it |
| POST | /meals | yes | Log a meal: food_id, quantity_g, optional date and meal_type |
| GET | /meals | yes | One day's meals plus totals: ?date=YYYY-MM-DD (default today) |
| DELETE | /meals/{id} | yes | Delete one of your meal entries |
| GET | /stats/nutrition | yes | Calories and macros per day: ?days=7 |
| POST | /advice | yes | AI coaching advice from your last 14 days: ?lang=en or ar. Demo text (`is_mock: true`) until a provider is configured |
| POST | /chat | yes | Talk to the AI coach: `{message, history[]}`, ?lang=auto, en or ar. The app keeps the history; the last 10 turns are used |

Protected routes need the header: `Authorization: Bearer <token>`

**PR rule:** a set gets `is_pr: true` only if its estimated 1RM beats your previous best for that
exercise. The first time you ever do an exercise is not flagged.

## Connecting a free AI provider (optional)

Without this, `/advice` and `/chat` work but return clearly marked demo text (`is_mock: true`).

1. Get a free API key: Google Gemini at aistudio.google.com, Groq at console.groq.com/keys, or OpenRouter at openrouter.ai/keys.
2. Open your real `backend/.env` file (not `.env.example`) and fill in three lines (the addresses are in `.env.example`):
   `LLM_BASE_URL`, `LLM_MODEL` (copy a model name from the provider's own list and check it is on the free tier) and `LLM_API_KEY`.
3. Restart the server and try **POST /advice** in `/docs`. `is_mock` should now be `false`.

Notes:
- All three providers use the same OpenAI-compatible format, so switching provider only means changing those three lines.
- Free tiers are small and their limits change. Each user gets `AI_REQUESTS_PER_USER_PER_DAY` requests a day (default 20, resets when the server restarts).
- The key lives only in `.env`. Never commit it, paste it in a chat, or put it in a screenshot.
- The AI only receives a summary (goal, weight, age, 1RMs, sets per muscle, average calories). No email, no name.
- Errors the app should handle: **429** (daily allowance or provider quota used up), **502** (provider rejected the request or sent a bad answer), **504** (provider too slow).
- If answers come back empty with a Gemini "thinking" model, set `LLM_REASONING_EFFORT=low` in `.env`.
- Test your settings any time with `python scripts/check_ai.py`.
- The tests never call a real provider, so `python -m pytest` needs no key and never uses the one in your `.env`.

## Food data (USDA + your own local foods)

1. Download the **CSV** versions of **Foundation Foods** and **SR Legacy** from https://fdc.nal.usda.gov/download-datasets
2. Extract them into `backend/data/usda_raw/foundation/` and `backend/data/usda_raw/sr_legacy/`
   (the `.csv` files can sit in a sub-folder; they are searched for). This folder is git-ignored.
3. `python scripts/build_foods_seed.py` creates `data/foods_seed.json` (small; **commit this file**).
4. `python scripts/import_foods.py` loads it into your database. Teammates just get it on first start.
5. Local dishes: fill in `data/custom_foods.csv` (values **per 100 g**). Open it in Excel or Google Sheets and save as
   **CSV UTF-8** so the Arabic stays correct. Rows with empty values are skipped. Then run `import_foods.py` again.

Credit: food data from USDA FoodData Central (public domain, CC0).

## SQLite upgrades and recovery

Run these commands from `backend/`. The examples use the default `ironcoach.db`.
If you set `DATABASE_URL`, use the actual SQLite file path in both commands.

```powershell
python scripts/db_maintenance.py backup ironcoach.db before-upgrade.db
python scripts/db_maintenance.py restore before-upgrade.db recovered.db
```

Backup takes a consistent snapshot including committed changes in SQLite's write-ahead log.
Restore creates a separate, integrity-checked file. Both commands require a new destination
on a filesystem supporting hard links (such as NTFS). Store a separate private copy of
important backups, which contain account hashes and personal records.

To use a restored file, stop the API and import scripts, set
`DATABASE_URL=sqlite:///./recovered.db` in the effective environment or `backend/.env`,
then restart. Check a known workout or meal. Keep the original file until you verify
recovery. A backup restores data as of the snapshot time.

On startup and food import, an empty SQLite database starts at the current schema
version (v9). A recognized older file gets a sibling snapshot before schema changes.
For example, upgrading from v4 creates `<database-name>.pre-v5-<UTC timestamp>.db`.
The v9 upgrade adds personal nutrition recommendation history. A v8 database gets a sibling `pre-v9` snapshot before upgrade. See [Stage 5](../docs/ANES_STAGE5.md) for retention and recovery.
The v8 upgrade adds bodyweight measurements, import receipts and daily food log confirmations. Upgrading a v7 file creates a `pre-v8` snapshot.
The oldest
layout gains the current fields while preserving IDs and relationships. Historical
PR flags default to false, exercise metadata lists start empty, and existing shared
foods have source `custom`. Unknown layouts and newer versions stop initialization.

SQLite tracks the revision in `PRAGMA user_version`. Changes to a database schema need
a new numbered migration, a frozen schema definition and a populated upgrade test.
Keep earlier revisions intact. Migration and version recording commit together.
Migration requires space for the snapshot and temporary table copies.

## Notes for the Flutter developer

- Login uses **form-encoded** data, not JSON: fields `username` (the email) and `password`.
- Everything else uses JSON.
- Android emulator reaches the host computer at `http://10.0.2.2:8000`, not `localhost`.
- To let a phone connect, start the server with: `uvicorn app.main:app --reload --host 0.0.0.0`

## Project layout

```
app/
  main.py          app entry point, startup, seeding
  config.py        settings read from .env
  database.py      database connection
  models.py        database tables
  schemas.py       request/response shapes
  security.py      password hashing + JWT tokens
  deps.py          "who is the logged-in user" helper
  routers/         endpoints (auth, workouts, foods, meals, stats, advice)
  services/        business logic (one_rm, exercise_import, food_import, usda_build, nutrition)
data/              bundled exercise library (free-exercise-db)
scripts/           helper scripts (export_openapi.py)
tests/             automated tests
```

## TODO

- [x] Exercise library import, last-session, PR flag, activity, muscle volume
- [x] Foods, meal logging, nutrition stats (code done; waiting for the real USDA seed)
- [x] Real LLM call in /advice and /chat (code + tests done; waiting for a provider key)
- [x] SQLite version 1 migration and backup/restore

## Disposable graduation demo

Use the [demo guide](../docs/DEMO_GUIDE.md) for a fresh SQLite database and synthetic accounts. See the [security review](../docs/SECURITY_REVIEW.md) for deployment and backup limits.
