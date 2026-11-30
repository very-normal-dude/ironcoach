"""Tests for the helper commands scripts/check_setup.py and scripts/check_ai.py."""
import importlib.util
import json
import shutil
import sqlite3
import subprocess
from pathlib import Path

import httpx
import pytest
from sqlalchemy import create_engine

from app.config import settings
from app.services import llm

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"


def load_script(name):
    spec = importlib.util.spec_from_file_location(f"script_{name}", SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


check_setup = load_script("check_setup")
check_ai = load_script("check_ai")


def statuses(results, text):
    return [status for status, title, _ in results if text in title]


# ---------------- check_setup ----------------
def test_location_check(tmp_path):
    backend = tmp_path / "backend"
    backend.mkdir()
    assert check_setup.check_location(backend, backend)[0][0] == "OK"
    wrong = check_setup.check_location(backend, tmp_path)[0]
    assert wrong[0] == "WARN" and "cd backend" in wrong[2]


def test_env_file_checks(tmp_path, monkeypatch):
    monkeypatch.delenv("SECRET_KEY", raising=False)
    (tmp_path / ".env.txt").write_text("SECRET_KEY=abc")
    status, title, hint = check_setup.check_env_file(tmp_path)[0]
    assert status == "FAIL" and ".env.txt" in title and "Rename-Item .env.txt .env" in hint
    (tmp_path / ".env.txt").unlink()

    assert check_setup.check_env_file(tmp_path)[0][0] == "FAIL"                      # no .env yet
    (tmp_path / ".env").write_text("SECRET_KEY=change-this-to-a-long-random-string\n")
    assert check_setup.check_env_file(tmp_path)[0][0] == "FAIL"                      # still the example value
    (tmp_path / ".env").write_text('# comment\nSECRET_KEY="' + "a1" * 32 + '"\n')
    assert check_setup.check_env_file(tmp_path)[0][0] == "OK"


def test_data_file_checks(tmp_path):
    empty = check_setup.check_data_files(tmp_path)
    assert statuses(empty, "free_exercise_db") == ["FAIL"] and statuses(empty, "foods_seed") == ["WARN"]

    data = tmp_path / "data"
    data.mkdir()
    (data / "free_exercise_db.json").write_text("[]")
    (data / "foods_seed.json").write_text(json.dumps([{"name": "a"}, {"name": "b"}]))
    (data / "custom_foods.csv").write_text(
        "name,name_ar,calories,protein_g,carbs_g,fat_g,notes\nHummus,حمص,166,7.9,14.3,9.6,\nFalafel,فلافل,,,,,\n",
        encoding="utf-8-sig",
    )
    good = check_setup.check_data_files(tmp_path)
    assert statuses(good, "Exercise library") == ["OK"]
    assert any("(2 foods)" in title for _, title, _ in good)
    assert any("1 of 2" in title for _, title, _ in good)

    (data / "foods_seed.json").write_text("{not json")
    assert statuses(check_setup.check_data_files(tmp_path), "damaged") == ["FAIL"]


def test_database_checks(tmp_path):
    assert check_setup.check_database(tmp_path)[0][0] == "INFO"                     # no file yet

    old = sqlite3.connect(tmp_path / "ironcoach.db")                                # a database from an old version
    old.execute("CREATE TABLE exercises (id INTEGER PRIMARY KEY, name TEXT)")
    old.commit()
    old.close()
    status, title, hint = check_setup.check_database(tmp_path)[0]
    assert status == "FAIL" and "Unrecognized" in title and "Keep the original" in hint

    (tmp_path / "ironcoach.db").unlink()
    from app import models  # noqa: F401
    from app.database import Base

    Base.metadata.create_all(bind=create_engine(f"sqlite:///{tmp_path / 'ironcoach.db'}"))
    assert check_setup.check_database(tmp_path)[0][0] == "INFO"  # recognized, unversioned


@pytest.mark.skipif(shutil.which("git") is None, reason="git is not installed")
def test_git_checks(tmp_path):
    repo = tmp_path / "ironcoach"
    backend = repo / "backend"
    backend.mkdir(parents=True)
    subprocess.run(["git", "-C", str(repo), "init", "-q"], check=True)

    unprotected = check_setup.check_git(backend, repo)
    assert statuses(unprotected, "does NOT ignore").count("FAIL") == 4

    (repo / ".gitignore").write_text(".env\n*.db\n.venv/\nbackend/data/usda_raw/\n")
    protected = check_setup.check_git(backend, repo)
    assert "FAIL" not in [s for s, _, _ in protected]

    (backend / ".env").write_text("SECRET_KEY=x")
    subprocess.run(["git", "-C", str(repo), "add", "-f", "backend/.env"], check=True)
    leaked = check_setup.check_git(backend, repo)
    assert statuses(leaked, "tracking") == ["FAIL"]


def test_not_a_git_repo_is_skipped_politely(tmp_path):
    results = check_setup.check_git(tmp_path / "backend", tmp_path)
    assert results[0][0] in ("INFO", "WARN")  # INFO normally; WARN only when git itself is missing


def test_check_all_on_a_healthy_layout_has_no_failures(tmp_path):
    backend = tmp_path / "backend"
    (backend / "data").mkdir(parents=True)
    (backend / "data" / "free_exercise_db.json").write_text("[]")
    (backend / "data" / "foods_seed.json").write_text("[]")
    (backend / ".env").write_text("SECRET_KEY=" + "ab" * 32)
    results = check_setup.check_all(backend=backend, repo=tmp_path, cwd=backend)
    assert "FAIL" not in [status for status, _, _ in results]


# ---------------- check_ai ----------------
def configure(monkeypatch, handler, key="secret-key-123"):
    monkeypatch.setattr(settings, "llm_api_key", key)
    monkeypatch.setattr(settings, "llm_model", "test-model")
    monkeypatch.setattr(settings, "llm_base_url", "https://ai.example.test/v1")
    monkeypatch.setattr(llm, "_transport", httpx.MockTransport(handler))


def test_check_ai_when_nothing_is_configured(monkeypatch):
    for name in ("llm_api_key", "llm_model", "llm_base_url"):
        monkeypatch.setattr(settings, name, "")
    ok, lines = check_ai.diagnose()
    text = "\n".join(lines)
    assert ok is False and "LLM_API_KEY" in text and "LLM_MODEL" in text and "aistudio.google.com" in text


def test_check_ai_success_never_prints_the_key(monkeypatch):
    configure(monkeypatch, lambda r: httpx.Response(200, json={"choices": [{"message": {"content": "Hello from the fake AI!"}}]}))
    ok, lines = check_ai.diagnose()
    text = "\n".join(lines)
    assert ok is True and "Hello from the fake AI!" in text and "ai.example.test" in text and "test-model" in text
    assert "secret-key-123" not in text


@pytest.mark.parametrize("status, expect", [(401, "LLM_API_KEY"), (404, "LLM_MODEL"), (429, "Wait a minute"), (500, "HTTP 500")])
def test_check_ai_explains_failures(monkeypatch, status, expect):
    configure(monkeypatch, lambda r: httpx.Response(status, json={}))
    ok, lines = check_ai.diagnose()
    text = "\n".join(lines)
    assert ok is False and expect in text and "secret-key-123" not in text


def test_check_ai_warns_about_quotes_around_the_key(monkeypatch):
    configure(monkeypatch, lambda r: httpx.Response(200, json={"choices": [{"message": {"content": "hi"}}]}), key='"secret-key-123"')
    ok, lines = check_ai.diagnose()
    assert "quote marks" in "\n".join(lines)


def test_database_check_uses_configured_restore_path(tmp_path, monkeypatch):
    monkeypatch.setenv("DATABASE_URL", "sqlite:///./recovered.db")
    from app.migrations import initialize_database

    initialize_database(create_engine(f"sqlite:///{tmp_path / 'recovered.db'}"))
    assert check_setup.check_database(tmp_path)[0][0] == "OK"
    assert not (tmp_path / "ironcoach.db").exists()
