"""Checks that this computer is set up correctly for the IronCoach backend.

Run from the backend/ folder:
    python scripts/check_setup.py

It only reads things. It changes nothing and never prints your secrets.
Every [FAIL] line comes with the fix.
"""
import csv
import importlib.util
import json
import shutil
import sqlite3
import subprocess
import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

Result = tuple[str, str, str]  # (status, title, hint)  status: OK | WARN | FAIL | INFO

# import name(s) -> name to pip install
REQUIRED_PACKAGES = {
    ("fastapi",): "fastapi",
    ("uvicorn",): "uvicorn",
    ("sqlalchemy",): "sqlalchemy",
    ("pydantic",): "pydantic",
    ("pydantic_settings",): "pydantic-settings",
    ("python_multipart", "multipart"): "python-multipart",
    ("bcrypt",): "bcrypt",
    ("jwt",): "PyJWT",
    ("httpx",): "httpx",
    ("pytest",): "pytest",
}


def check_location(backend: Path, cwd: Path) -> list[Result]:
    if cwd.resolve() == backend.resolve():
        return [("OK", "You are in the backend folder", "")]
    return [(
        "WARN",
        f"You are in {cwd}, not in the backend folder",
        "The server reads .env from the folder you start it in. Run: cd backend",
    )]


def check_python() -> list[Result]:
    results: list[Result] = []
    v = sys.version_info
    if v >= (3, 10):
        results.append(("OK", f"Python {v.major}.{v.minor}.{v.micro}", ""))
    else:
        results.append(("FAIL", f"Python {v.major}.{v.minor} is too old", "Install Python 3.10 or newer from python.org"))
    in_venv = sys.prefix != getattr(sys, "base_prefix", sys.prefix)
    if in_venv:
        results.append(("OK", "Virtual environment is active", ""))
    else:
        results.append((
            "FAIL",
            "Virtual environment is NOT active",
            "Windows PowerShell:  .venv\\Scripts\\Activate.ps1\n"
            "Mac or Linux:        source .venv/bin/activate\n"
            "No .venv folder yet?  python -m venv .venv   (then activate it)",
        ))
    missing = [pip for names, pip in REQUIRED_PACKAGES.items() if not any(importlib.util.find_spec(n) for n in names)]
    if missing:
        results.append((
            "FAIL",
            "Missing packages: " + ", ".join(missing),
            "Run (with the virtual environment active):  python -m pip install -r requirements.txt",
        ))
    else:
        results.append(("OK", "All required packages are installed", ""))
    return results


def check_env_file(backend: Path) -> list[Result]:
    env, wrong = backend / ".env", backend / ".env.txt"
    if wrong.exists():
        return [(
            "FAIL",
            "Found .env.txt instead of .env",
            "Windows hides file extensions, so the name got a .txt added.\n"
            "PowerShell, in backend:  Rename-Item .env.txt .env",
        )]
    try:
        from pydantic import ValidationError
        from app.jwt_settings import JWTSettings
    except ImportError:
        return [("FAIL", "Cannot check SECRET_KEY", "Install backend/requirements.txt first.")]
    try:
        JWTSettings(_env_file=env)
    except ValidationError:
        return [(
            "FAIL", "SECRET_KEY is missing or unsuitable",
            "Follow the key generation instructions in backend/README.md.",
        )]
    return [("OK", "SECRET_KEY is configured", "")]



def check_data_files(backend: Path) -> list[Result]:
    results: list[Result] = []
    data = backend / "data"
    exercises = data / "free_exercise_db.json"
    results.append(
        ("OK", "Exercise library file is present", "")
        if exercises.exists()
        else ("FAIL", "data/free_exercise_db.json is missing", "Run: git pull   (the file is part of the project)")
    )
    seed = data / "foods_seed.json"
    if seed.exists():
        try:
            count = len(json.loads(seed.read_text(encoding="utf-8")))
            results.append(("OK", f"Foods seed file is present ({count} foods)", ""))
        except ValueError:
            results.append(("FAIL", "data/foods_seed.json is damaged", "Rebuild it: python scripts/build_foods_seed.py"))
    else:
        results.append((
            "WARN",
            "data/foods_seed.json is missing, so the food list will be empty",
            "Run: git pull   (it is committed in the project)\nOr rebuild it from the USDA files: python scripts/build_foods_seed.py",
        ))
    custom = data / "custom_foods.csv"
    if custom.exists():
        total = filled = 0
        with custom.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle):
                if not (row.get("name") or "").strip():
                    continue
                total += 1
                if all((row.get(k) or "").strip() for k in ("calories", "protein_g", "carbs_g", "fat_g")):
                    filled += 1
        results.append(("INFO", f"Local dishes with nutrition values: {filled} of {total}", "Fill custom_foods.csv, then run: python scripts/import_foods.py"))
    return results


def check_database(backend: Path) -> list[Result]:
    try:
        from sqlalchemy.engine import make_url
        from sqlalchemy.exc import ArgumentError
        from pydantic_settings import BaseSettings
    except ImportError:
        return [("FAIL", "Cannot inspect database configuration", "Install backend/requirements.txt first.")]

    class DatabaseLocation(BaseSettings):
        database_url: str = "sqlite:///./ironcoach.db"
        model_config = {"extra": "ignore", "hide_input_in_errors": True}

    try:
        url = make_url(DatabaseLocation(_env_file=backend / ".env").database_url)
    except (ValueError, ArgumentError):
        return [("FAIL", "Invalid backend configuration", "Check DATABASE_URL.")]
    if url.get_backend_name() != "sqlite" or url.query.get("uri") == "true":
        return [("INFO", "SQLite file check skipped for this database URL", "")]
    if not url.database or url.database == ":memory:":
        return [("INFO", "Using an in-memory SQLite database", "")]
    db_path = backend / url.database
    if not db_path.exists():
        return [("INFO", "No database file yet", "It is created (and filled with exercises and foods) the first time the server starts.")]
    try:
        from contextlib import closing
        from app.migrations import database_state

        with closing(sqlite3.connect(db_path.resolve().as_uri() + "?mode=ro", uri=True)) as db:
            state = database_state(db)
            if state == "current":
                return [("OK", "Database schema is up to date", "")]
            return [("INFO", f"Database state: {state}", "Start the backend to initialize or upgrade it.")]
    except (sqlite3.Error, ValueError) as error:
        return [("FAIL", f"Database check failed: {error}", "Keep the original. See README.md, SQLite upgrades and recovery.")]



def check_git(backend: Path, repo: Path) -> list[Result]:
    git = shutil.which("git")
    if not git:
        return [("WARN", "Git was not found, so the Git checks were skipped", "Install Git from git-scm.com")]

    def run(*args: str) -> subprocess.CompletedProcess:
        return subprocess.run([git, "-C", str(repo), *args], capture_output=True, text=True, timeout=20)

    if run("rev-parse", "--is-inside-work-tree").returncode != 0:
        return [("INFO", "Not inside a Git repository, so the Git checks were skipped", "")]
    rel = backend.resolve().relative_to(repo.resolve()).as_posix()
    results: list[Result] = []
    for name, why in ((".env", "your secrets"), ("ironcoach.db", "your local database"), (".venv/x", "the virtual environment"), ("data/usda_raw/x", "the raw USDA download")):
        path = f"{rel}/{name}"
        if run("check-ignore", "-q", path).returncode == 0:
            results.append(("OK", f"Git ignores {name.split('/')[0]} ({why})", ""))
        else:
            first = name.split("/")[0]
            line = f"{rel}/{first}/" if "/" in name else f"{first}"
            results.append(("FAIL", f"Git does NOT ignore {first} ({why})", f"Add this line to the .gitignore in the top folder:  {line}"))
    tracked = [
        p for p in run("ls-files", f"{rel}/.env", f"{rel}/ironcoach.db", f"{rel}/.venv", f"{rel}/data/usda_raw").stdout.split() if p
    ]
    if tracked:
        results.append((
            "FAIL",
            f"Git is tracking files that must stay private or local ({len(tracked)}), e.g. {tracked[0]}",
            f"Stop tracking them (the files stay on your computer):  git rm -r --cached {tracked[0].split('/')[0]}/{tracked[0].split('/')[1]}",
        ))
    else:
        results.append(("OK", "Git is not tracking .env, the database, .venv or the raw USDA files", ""))
    return results


def check_ai() -> list[Result]:
    try:
        from app.config import settings
    except Exception:
        return []
    if settings.llm_api_key and settings.llm_model and settings.llm_base_url:
        return [("OK", "AI provider settings are filled in", "Test them for real with:  python scripts/check_ai.py")]
    return [("INFO", "AI is in demo mode (no provider configured)", "That is fine until you have a key. Steps are in README.md, section 'Connecting a free AI provider'.")]


def check_all(backend: Path = BACKEND, repo: Path | None = None, cwd: Path | None = None) -> list[Result]:
    backend = Path(backend)
    repo = Path(repo) if repo else backend.parent
    results: list[Result] = []
    results += check_location(backend, Path(cwd) if cwd else Path.cwd())
    results += check_python()
    key_results = check_env_file(backend)
    results += key_results
    results += check_data_files(backend)
    if all(status != "FAIL" for status, _, _ in key_results):
        results += check_database(backend)
    results += check_git(backend, repo)
    results += check_ai()
    return results


def main() -> None:
    labels = {"OK": "[ OK ]", "WARN": "[WARN]", "FAIL": "[FAIL]", "INFO": "[INFO]"}
    results = check_all()
    for status, title, hint in results:
        print(f"{labels[status]} {title}")
        for line in hint.splitlines():
            print(f"        {line}")
    fails = sum(1 for r in results if r[0] == "FAIL")
    warns = sum(1 for r in results if r[0] == "WARN")
    print()
    if fails:
        print(f"{fails} problem(s) to fix (see the [FAIL] lines above), {warns} warning(s).")
    else:
        print(f"No problems found. {warns} warning(s).")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
