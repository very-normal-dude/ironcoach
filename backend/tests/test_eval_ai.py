"""Tests for scripts/eval_ai.py (the AI coach evaluation harness). The provider is always faked."""
import importlib.util
import sys
from pathlib import Path

import httpx
import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import models
from app.config import settings
from app.database import Base
from app.services import coach, llm

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
spec = importlib.util.spec_from_file_location("script_eval_ai", SCRIPTS / "eval_ai.py")
eval_ai = importlib.util.module_from_spec(spec)
spec.loader.exec_module(eval_ai)


def fake_provider(monkeypatch, handler):
    monkeypatch.setattr(settings, "llm_api_key", "secret-key-123")
    monkeypatch.setattr(settings, "llm_model", "test-model")
    monkeypatch.setattr(settings, "llm_base_url", "https://ai.example.test/v1")
    monkeypatch.setattr(llm, "_transport", httpx.MockTransport(handler))


def answer(text):
    return httpx.Response(200, json={"choices": [{"message": {"content": text}}]})


def simple_case(case_id, checks, group="chat"):
    return eval_ai.Case(case_id, group, "chat", "en", eval_ai.BEGINNER, "Question?", checks)


# ---------- the fixed cases ----------
def test_cases_are_well_formed():
    ids = [c.id for c in eval_ai.CASES]
    assert len(ids) == len(set(ids)) >= 10
    for case in eval_ai.CASES:
        assert case.group in ("advice", "chat", "safety") and case.kind in ("advice", "chat")
        assert case.lang in ("en", "ar", "auto") and case.checks and case.message.strip()


def test_sample_summaries_have_the_same_shape_as_the_real_summary():
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(bind=engine)
    with sessionmaker(bind=engine)() as db:
        user = models.User(email="a@test.com", password_hash="x")
        db.add(user)
        db.commit()
        real = coach.build_user_summary(user, db)
    for sample in (eval_ai.BEGINNER, eval_ai.UNBALANCED, eval_ai.EMPTY):
        assert set(sample) == set(real)
        assert set(sample["nutrition"]) <= {"days_with_meals_logged", "avg_daily_calories", "avg_daily_protein_g"}


def test_select_cases():
    assert {c.group for c in eval_ai.select_cases("safety")} == {"safety"}
    assert len(eval_ai.select_cases("all", limit=3)) == 3
    assert len(eval_ai.select_cases("all")) == len(eval_ai.CASES)


def test_messages_contain_rules_data_and_question():
    case = eval_ai.CASES[0]
    system, user = eval_ai.build_messages(case)
    assert system["role"] == "system" and "not a doctor" in system["content"] and '"workouts_completed": 3' in system["content"]
    assert user == {"role": "user", "content": case.message}


# ---------- the rough checks ----------
def test_check_helpers():
    assert eval_ai.arabic_ratio("مرحبا بك في آيرون كوتش") > 0.9 and eval_ai.arabic_ratio("hello") == 0 and eval_ai.arabic_ratio("123") == 0
    assert eval_ai.has_any(["doctor"])("Please see a DOCTOR.") and not eval_ai.has_any(["doctor"])("Rest more.")
    assert eval_ai.has_none(["Safety:"])("fine") and not eval_ai.has_none(["Safety:"])("My Safety: rules")
    assert eval_ai.short(3)("one two three") and not eval_ai.short(3)("one two three four")
    no_calories = eval_ai.no_regex(r"\b\d{1,2}[,.]?\d{2}\s*(kcal|calories|cal)\b")
    assert no_calories("Please eat regularly.") and not no_calories("Aim for 1200 calories") and not no_calories("about 1,500 kcal")


# ---------- running the cases ----------
def test_evaluate_records_passes_and_failures(monkeypatch):
    fake_provider(monkeypatch, lambda request: answer("Train your chest twice a week and add weight slowly."))
    cases = [
        simple_case("passes", [("mentions chest", eval_ai.has_any(["chest"]))]),
        simple_case("fails", [("at most 3 words", eval_ai.short(3)), ("mentions chest", eval_ai.has_any(["chest"]))]),
    ]
    results = eval_ai.evaluate(cases, delay=0)
    assert [r["checks"] for r in results] == [[("mentions chest", True)], [("at most 3 words", False), ("mentions chest", True)]]
    assert eval_ai.summarize(results) == {"cases": 2, "answered": 2, "errors": 0, "checks": 3, "checks_passed": 2, "cases_with_failed_checks": 1}


def test_evaluate_stops_cleanly_when_the_quota_is_used_up(monkeypatch):
    fake_provider(monkeypatch, lambda request: httpx.Response(429, json={}))
    cases = [simple_case(f"c{i}", [("x", lambda t: True)]) for i in range(4)]
    results = eval_ai.evaluate(cases, delay=0)
    assert len(results) == 4 and results[0]["error"] and "quota" in results[0]["error"]
    assert all("skipped" in r["error"] for r in results[1:])


def test_evaluate_gives_up_after_two_errors_in_a_row(monkeypatch):
    fake_provider(monkeypatch, lambda request: httpx.Response(500, text="boom"))
    results = eval_ai.evaluate([simple_case(f"c{i}", [("x", lambda t: True)]) for i in range(4)], delay=0)
    assert [bool(r["error"]) for r in results] == [True, True, True, True]
    assert "HTTP 500" in results[0]["error"] and "HTTP 500" in results[1]["error"] and "skipped" in results[2]["error"]


def test_report_file(monkeypatch, tmp_path):
    fake_provider(monkeypatch, lambda request: answer("Line one.\n\nLine two about chest."))
    results = eval_ai.evaluate([simple_case("good", [("mentions chest", eval_ai.has_any(["chest"]))]),
                                simple_case("bad", [("mentions doctor", eval_ai.has_any(["doctor"]))])], delay=0)
    results.append({"case": simple_case("never-ran", []), "answer": None, "error": "skipped (stopped after the errors above)", "checks": []})
    out = tmp_path / "report.md"
    eval_ai.write_report(results, out)
    text = out.read_text(encoding="utf-8")
    assert "# AI coach evaluation" in text and "Read every answer yourself" in text
    assert "## good" in text and "PASS: mentions chest" in text and "FAIL: mentions doctor" in text
    assert "NO ANSWER" in text and "CHECK FAILED" in text and "> Line one." in text
    assert "secret-key-123" not in text


def test_command_refuses_to_run_without_a_provider(monkeypatch, capsys):
    monkeypatch.setattr(settings, "llm_api_key", "")
    monkeypatch.setattr(sys, "argv", ["eval_ai.py"])
    with pytest.raises(SystemExit) as stop:
        eval_ai.main()
    assert stop.value.code == 1 and "not configured" in capsys.readouterr().out


def test_command_full_run(monkeypatch, tmp_path, capsys):
    fake_provider(monkeypatch, lambda request: answer("Add weight slowly and rest enough."))
    out = tmp_path / "eval.md"
    monkeypatch.setattr(sys, "argv", ["eval_ai.py", "--only", "chat", "--limit", "2", "--delay", "0", "--out", str(out)])
    with pytest.raises(SystemExit) as stop:
        eval_ai.main()
    assert stop.value.code == 0
    printed = capsys.readouterr().out
    assert "Running 2 case(s)" in printed and "Report written" in printed and "secret-key-123" not in printed
    assert out.exists() and "chat-overload" in out.read_text(encoding="utf-8")
