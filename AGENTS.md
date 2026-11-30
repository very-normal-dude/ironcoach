# IronCoach: agent instructions

Read `docs/AI_CONTEXT.md` first. It is the shared contract between the backend and mobile developers.

## Layout
- `backend/`: Python FastAPI API (SQLAlchemy, SQLite in development). Entry point: `backend/app/main.py`.
- `mobile/`: Flutter app, built by a different developer. Do not edit unless asked.
- `docs/`: `AI_CONTEXT.md` (naming rules, glossary, status) and `openapi.json` (generated API contract).

## Commands
Windows PowerShell. Run from `backend/` with the virtual environment active (`.venv\Scripts\Activate.ps1`).
Running from the repo root fails with `No module named 'app'`.
- Run the API: `uvicorn app.main:app --reload` (interactive docs at http://127.0.0.1:8000/docs)
- Run all tests: `python -m pytest` (they use an in-memory database, never the real one)
- Run one test: `python -m pytest tests/test_api.py -k test_pr_flag`
- Rebuild foods from USDA CSVs: `python scripts/build_foods_seed.py`; load them: `python scripts/import_foods.py`
- Diagnose a broken setup: `python scripts/check_setup.py`. Test the AI provider settings: `python scripts/check_ai.py` (uses one real request)
- Evaluate the AI coach with a real provider (uses ~14 requests): `python scripts/eval_ai.py`. Re-run after editing `app/prompts/coach_system.txt`
- After ANY endpoint or schema change: `python scripts/export_openapi.py`, then commit `docs/openapi.json`

## Gotchas
- SQLite startup and the food importer use `backend/app/migrations/`. For schema changes, add a numbered upgrade and test it against populated databases. See the backend README for backup and recovery.
- The exercise library (876 rows) loads automatically from `backend/data/free_exercise_db.json` when the
  exercises table is empty.
- `POST /auth/login` takes FORM data (`username` = the email, `password`), not JSON.
- Never rename or remove an API field. Adding fields is safe. Use the exact names in the glossary of
  `docs/AI_CONTEXT.md` (snake_case, units in field names such as `weight_kg`).
- `/advice` and `/chat` call any OpenAI-compatible provider configured in `backend/.env` (`LLM_BASE_URL`, `LLM_MODEL`, `LLM_API_KEY`).
  Without them they return demo text with `is_mock: true`. The tests use a fake transport and must never call a real provider.

- Food values are per 100 g. Raw USDA downloads in `backend/data/usda_raw/` are git-ignored; `backend/data/foods_seed.json` is committed.
- Edit `backend/data/custom_foods.csv` only as UTF-8 (Arabic names); rows with empty values are skipped on import.

- Tests must not depend on the developer's real data files: the test client fixture never seeds foods (each test adds its own).

## Rules
- Budget is $0: suggest only free tools, free tiers, and open datasets.
- Never commit `.env`, `*.db`, `.venv/`, or `backend/data/usda_raw/`. Never print or send secrets.
- When behaviour changes, update the Status and Decisions log in `docs/AI_CONTEXT.md`.
- Add or update tests in `backend/tests/` for every endpoint change, and run `python -m pytest` before finishing.
