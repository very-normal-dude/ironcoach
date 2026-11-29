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
    if not env.exists():
        return [(
            "WARN",
            "No .env file yet",
            "Optional for now. You need it for a real SECRET_KEY and for the AI key.\n"
            "PowerShell, in backend:  copy .env.example .env",
        )]
    values = {}
    for line in env.read_text(encoding="utf-8", errors="ignore").splitlines():
        if "=" in line and not line.lstrip().startswith("#"):
            key, _, value = line.partition("=")
            values[key.strip()] = value.strip().strip('"').strip("'")
    secret = values.get("SECRET_KEY", "")
    if not secret or secret.startswith("change-this"):
        return [(
            "WARN",
            ".env exists but SECRET_KEY is still the example value",
            'Generate one:  python -c "import secrets; print(secrets.token_hex(32))"\n'
            "Paste the result after SECRET_KEY= in .env",
        )]
    return [("OK", ".env exists and has its own SECRET_KEY", "")]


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
    db_path = backend / "ironcoach.db"
    if not db_path.exists():
        return [("INFO", "No database file yet", "It is created (and filled with exercises and foods) the first time the server starts.")]
    try:
        from app import models  # noqa: F401  (registers the tables)
        from app.database import Base

        expected = {t.name: {c.name for c in t.columns} for t in Base.metadata.tables.values()}
        con = sqlite3.connect(db_path)
        problems, counts = [], {}
        for table, columns in expected.items():
            have = {row[1] for row in con.execute(f"PRAGMA table_info({table})")}
            if not have:
                problems.append(f"table {table} is missing")
            elif columns - have:
                problems.append(f"table {table} lacks {sorted(columns - have)}")
        for table in ("exercises", "foods"):
            if table in expected and not problems:
                counts[table] = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        con.close()
    except Exception as error:  # a damaged file or a missing package: say so plainly
        return [("FAIL", f"Could not read ironcoach.db ({type(error).__name__})", "Delete backend/ironcoach.db and start the server again (it only holds test data).")]
    if problems:
        return [(
            "FAIL",
            "The database file is older than the code: " + "; ".join(problems),
            "Stop the server, delete backend/ironcoach.db, and start it again.\nIt only holds test data. Exercises and foods are re-imported automatically.",
        )]
    return [("OK", f"Database is up to date ({counts.get('exercises', 0)} exercises, {counts.get('foods', 0)} foods)", "")]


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
    results += check_env_file(backend)
    results += check_data_files(backend)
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
