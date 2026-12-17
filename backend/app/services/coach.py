"""Builds what the AI sees (a compact summary of the user's data) and the prompts around it."""
import json
from datetime import date, timedelta
from pathlib import Path
from typing import Literal

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app import models
from app.services.nutrition import daily_nutrition

PROMPT_FILE = Path(__file__).resolve().parents[1] / "prompts" / "coach_system.txt"

LANGUAGE_INSTRUCTIONS = {
    "en": "Reply in English.",
    "ar": (
        "Reply in clear Modern Standard Arabic. Keep numbers and units easy to read; "
        "you may add the English name of an exercise or food in parentheses."
    ),
    "auto": "Reply in the same language the user writes in.",
}

ADVICE_REQUEST = "Give me my coaching advice for the coming week, based on my data."


def build_user_summary(user: models.User, db: Session, days: int = 14, *, closed_dates: bool = False) -> dict:
    """Build the legacy app summary. The external prompt excludes private fields."""
    today = date.today()
    since = today - timedelta(days=days - 1 if closed_dates else days)
    sessions = db.scalars(
        select(models.WorkoutSession)
        .where(models.WorkoutSession.user_id == user.id, models.WorkoutSession.date >= since)
        .options(selectinload(models.WorkoutSession.sets).selectinload(models.WorkoutSet.exercise))
    ).all()

    if closed_dates:
        sessions = [s for s in sessions if s.date <= today]

    best_by_exercise: dict[str, float] = {}
    sets_per_muscle_group: dict[str, int] = {}
    total_sets = 0
    for session in sessions:
        for s in session.sets:
            total_sets += 1
            name = s.exercise.name
            best_by_exercise[name] = max(best_by_exercise.get(name, 0), s.estimated_1rm_kg)
            group = s.exercise.muscle_group
            sets_per_muscle_group[group] = sets_per_muscle_group.get(group, 0) + 1

    eaten = daily_nutrition(db, user.id, since)
    if closed_dates:
        eaten = {d: totals for d, totals in eaten.items() if d <= today}
    nutrition = {"days_with_meals_logged": len(eaten)}
    if eaten:
        nutrition["avg_daily_calories"] = round(sum(d["calories"] for d in eaten.values()) / len(eaten), 1)
        nutrition["avg_daily_protein_g"] = round(sum(d["protein_g"] for d in eaten.values()) / len(eaten), 1)

    return {
        "goal": user.goal,
        "weight_kg": user.weight_kg,
        "age": user.age,
        "period_days": days,
        "workouts_completed": len(sessions),
        "total_sets": total_sets,
        "best_estimated_1rm_kg": best_by_exercise,
        "sets_per_muscle_group": sets_per_muscle_group,
        "nutrition": nutrition,
    }


def system_prompt(lang: Literal["en", "ar", "auto"], summary: dict) -> str:
    """The coach rules + language + the user's data summary. No email, name or password is ever in it."""
    rules = PROMPT_FILE.read_text(encoding="utf-8").replace(
        "{language_instruction}", LANGUAGE_INSTRUCTIONS[lang]
    )
    allowed = {
        "period_days", "workouts_completed", "total_sets",
        "best_estimated_1rm_kg", "sets_per_muscle_group", "saved_ates_recommendation",
    }
    provider_summary = {key: value for key, value in summary.items() if key in allowed}
    return f"{rules}\nUser data summary (JSON):\n{json.dumps(provider_summary, ensure_ascii=False)}"


def mock_advice(summary: dict, lang: str = "en") -> str:
    if lang == "ar":
        return (
            f"نصيحة تجريبية: عدد حصصك التدريبية خلال آخر {summary['period_days']} يومًا "
            f"هو {summary['workouts_completed']}. راعِ مبدأ التدرّج في الحمل: زد الوزن قليلًا "
            "أو أضف تكرارًا عندما تصبح المجموعات سهلة. (مزود الذكاء الاصطناعي غير متصل.)"
        )
    return (
        "MOCK ADVICE: You trained "
        f"{summary['workouts_completed']} time(s) in the last {summary['period_days']} days. "
        "Keep progressive overload in mind: add a little weight or a rep when sets feel easy. "
        "(Demo text: the AI provider is not connected yet.)"
    )


MOCK_CHAT_REPLY = "MOCK REPLY: The AI chat is not connected yet. This is demo text, not real advice."
MOCK_CHAT_REPLY_AR = "رد تجريبي: المحادثة مع المدرب الذكي غير متصلة حاليًا. هذا النص للعرض فقط."
