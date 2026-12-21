from collections import defaultdict
from datetime import date

from sqlalchemy import select
from sqlalchemy.orm import Session

from app import models

FIELDS = ("calories", "protein_g", "carbs_g", "fat_g")


def macros_for(food: models.Food, quantity_g: float) -> dict[str, float]:
    """Food values are per 100 g, so scale them to the amount eaten."""
    factor = quantity_g / 100
    return {name: round(getattr(food, name) * factor, 1) for name in FIELDS}


def daily_nutrition(db: Session, user_id: int, since: date) -> dict[date, dict[str, float]]:
    """Totals per day (calories, protein_g, carbs_g, fat_g, meals) since a date."""
    rows = db.execute(
        select(models.MealLog.date, models.MealLog.quantity_g, models.Food)
        .join(models.Food, models.Food.id == models.MealLog.food_id)
        .where(models.MealLog.user_id == user_id, models.MealLog.date.between(since, date.today()))
    ).all()

    totals: dict[date, dict[str, float]] = defaultdict(
        lambda: {**{f: 0.0 for f in FIELDS}, "meals": 0}
    )
    for day, quantity_g, food in rows:
        for name, value in macros_for(food, quantity_g).items():
            totals[day][name] += value
        totals[day]["meals"] += 1
    return {
        day: {k: (round(v, 1) if k != "meals" else v) for k, v in t.items()}
        for day, t in totals.items()
    }
