"""Read-only, consented coaching context derived from the authenticated account."""
from collections import defaultdict
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from app import models
from app.services.nutrition import FIELDS, daily_nutrition
from app.services.nutrition_history import assess_history
from app.services.intelligence.nutrition_snapshot import NutritionSnapshot


def training_context(db: Session, user_id: int, today: date) -> dict:
    start = today - timedelta(days=41)
    sets = models.WorkoutSet
    sessions = models.WorkoutSession
    rows = db.execute(
        select(sessions.date, sets)
        .join(sets, sets.session_id == sessions.id)
        .where(sessions.user_id == user_id, sessions.date.between(start, today))
        .options(selectinload(sets.exercise))
        .order_by(sessions.date.desc(), sessions.id.desc(), sets.id.desc())
    ).all()
    exercises = defaultdict(lambda: defaultdict(list))
    for day, recorded_set in rows:
        exercises[recorded_set.exercise.name][day].append(recorded_set)

    def day_summary(day, recorded):
        counts = defaultdict(int)
        for item in recorded:
            counts[(item.weight_kg, item.reps)] += 1
        return {
            "date": day.isoformat(),
            "sets": len(recorded),
            "reps": sum(s.reps for s in recorded),
            "sets_by_load_and_reps": [
                {"weight_kg": kg, "reps": reps, "sets": count}
                for (kg, reps), count in list(counts.items())[:12]
            ],
            "volume_kg": round(sum(s.weight_kg * s.reps for s in recorded), 1),
            "best_estimated_1rm_kg": max(s.estimated_1rm_kg for s in recorded),
            "max_weight_kg": max(s.weight_kg for s in recorded),
            "personal_records": sum(s.is_pr for s in recorded),
            "pain_reported": any(s.pain_reported is True for s in recorded),
            "pain_feedback_sets": sum(s.pain_reported is not None for s in recorded),
        }

    details = {}
    # Keep the prompt bounded. The most recently logged exercises come first.
    for name, days in list(exercises.items())[:30]:
        dated = list(days.items())
        details[name] = {
            "training_days": len(dated),
            "best_estimated_1rm_kg": max(s.estimated_1rm_kg for day in days.values() for s in day),
            "recent_days": [day_summary(day, recorded) for day, recorded in dated[:2]],
        }
    return {
        "window_start": start.isoformat(),
        "window_end": today.isoformat(),
        "exercise_count": len(exercises),
        "exercise_details": details,
        "exercise_details_truncated": len(exercises) > len(details),
    }


def nutrition_context(db: Session, user: models.User, today: date) -> dict:
    start = today - timedelta(days=27)
    logged = {day: total for day, total in daily_nutrition(db, user.id, start).items() if day <= today}
    complete = assess_history(db, user.id, today)
    averages = {
        key: round(sum(total[key] for total in logged.values()) / len(logged), 1)
        for key in FIELDS
    } if logged else None
    meal, food = models.MealLog, models.Food
    foods = db.execute(
        select(food.name, food.name_ar, func.sum(meal.quantity_g), func.count(meal.id))
        .join(food, meal.food_id == food.id)
        .where(meal.user_id == user.id, meal.date.between(start, today), food.owner_user_id.is_(None))
        .group_by(food.id, food.name, food.name_ar)
        .order_by(func.count(meal.id).desc(), food.id).limit(15)
    ).all()
    record = models.NutritionRecommendation
    latest = db.scalar(select(record).where(
        record.user_id == user.id, record.snapshot.is_not(None),
    ).order_by(record.previewed_at.desc(), record.id.desc()).limit(1))
    estimate = None
    if latest is not None and latest.feedback != "rejected":
        snapshot = NutritionSnapshot.model_validate(latest.snapshot)
        estimate = {
            "preview_date": latest.previewed_at.date().isoformat(),
            "source": snapshot.source,
            "estimated_maintenance_kcal_per_day": (
                snapshot.adaptive_kcal if snapshot.source == "adaptive" else snapshot.initial_kcal
            ),
            "historical": True,
            "uncertainty": snapshot.uncertainty,
            "ranges": snapshot.model_dump(mode="json", include={"ranges"})["ranges"],
        }
    return {
        "window_start": start.isoformat(),
        "window_end": today.isoformat(),
        "days_with_meals_logged": len(logged),
        "average_on_logged_days": averages,
        "today_logged_totals": logged.get(today),
        "recent_daily_logged_totals": {
            day.isoformat(): logged[day] for day in sorted(logged, reverse=True)[:14]
        },
        "frequent_catalog_foods": [
            {"name": name, "name_ar": name_ar, "total_quantity_g": round(grams, 1), "entries": count}
            for name, name_ar, grams, count in foods
        ],
        "confirmed_finished_days_last_28": complete["complete_intake_days"],
        "latest_saved_anes": estimate,
    }


def body_context(db: Session, user: models.User, today: date) -> dict:
    measurement = models.BodyweightMeasurement
    rows = db.execute(
        select(measurement.date, func.avg(measurement.weight_kg))
        .where(measurement.user_id == user.id, measurement.date <= today)
        .group_by(measurement.date).order_by(measurement.date.desc()).limit(90)
    ).all()
    latest = rows[0] if rows else None
    recent = [(day, kg) for day, kg in rows if day >= today - timedelta(days=89)]
    return {
        "age": user.age,
        "height_cm": user.height_cm,
        "profile_weight_kg": user.weight_kg,
        "current_weight_kg": round(latest[1], 2) if latest else user.weight_kg,
        "weight_source": "latest_logged_day_average" if latest else "profile",
        "latest_weight_date": latest[0].isoformat() if latest else None,
        "recent_weight_measurement_days": len(recent),
        "weight_change_kg": round(recent[0][1] - recent[-1][1], 2) if len(recent) >= 2 else None,
        "weight_change_start": recent[-1][0].isoformat() if len(recent) >= 2 else None,
        "goal": user.goal if user.goal in {"build_muscle", "lose_fat", "gain_strength", "maintain"} else None,
    }


def build_personal_context(db: Session, user: models.User, experience_level: str | None) -> dict:
    today = date.today()
    water = db.scalar(select(func.sum(models.WaterEntry.amount_ml)).where(
        models.WaterEntry.user_id == user.id, models.WaterEntry.date == today,
    ))
    return {
        "as_of_date": today.isoformat(),
        "profile": body_context(db, user, today),
        "experience_level_from_device": experience_level,
        "training": training_context(db, user.id, today),
        "nutrition": nutrition_context(db, user, today),
        "water": {"today_logged_ml": water, "goal_ml": user.water_goal_ml},
    }
