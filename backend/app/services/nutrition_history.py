"""Read-only evidence checks and transactional meal confirmation helpers."""

from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from hashlib import sha256
import json
from math import isfinite
from typing import Literal

from fastapi import HTTPException
from sqlalchemy import delete, select, update
from sqlalchemy.orm import Session, joinedload

from app import models
from app.services.nutrition import FIELDS

Completeness = Literal["complete", "incomplete", "unknown"]
WINDOW_DAYS = 28


def lock_account(db: Session, user_id: int) -> None:
    # A write lock before reading evidence avoids SELECT/UPDATE races on SQLite
    # and serializes same-account writes on PostgreSQL.
    db.execute(update(models.User).where(models.User.id == user_id).values(id=models.User.id))


def check_client_today(today: date) -> None:
    if abs((today - datetime.now(timezone.utc).date()).days) > 1:
        raise HTTPException(422, "Client local date must be within one day of UTC")


def check_measurement_date(day: date) -> None:
    if day > datetime.now(timezone.utc).date() + timedelta(days=1):
        raise HTTPException(422, "Measurement date is in the future")


def meals_in_window(db: Session, user_id: int, start: date, end: date) -> list[models.MealLog]:
    return list(db.scalars(
        select(models.MealLog)
        .where(models.MealLog.user_id == user_id, models.MealLog.date.between(start, end))
        .options(joinedload(models.MealLog.food))
        .order_by(models.MealLog.id)
    ))


def meal_revision(meals: list[models.MealLog]) -> str:
    evidence = [
        [meal.id, meal.food_id, meal.quantity_g, meal.meal_type,
         *[getattr(meal.food, field) for field in FIELDS]]
        for meal in meals
    ]
    return sha256(json.dumps(evidence, separators=(",", ":")).encode()).hexdigest()


def completeness(
    confirmation: models.NutritionDayConfirmation | None,
    meals: list[models.MealLog],
    revision: str,
) -> Completeness:
    if confirmation is None:
        return "unknown"
    if confirmation.status == "incomplete":
        return "incomplete"
    if meals and confirmation.meal_revision == revision:
        return "complete"
    return "unknown"


def invalidate_complete(db: Session, user_id: int, *dates: date) -> None:
    table = models.NutritionDayConfirmation
    db.execute(delete(table).where(
        table.user_id == user_id, table.date.in_(dates), table.status == "complete",
    ))


def assess_history(db: Session, user_id: int, today: date) -> dict:
    first_day = today - timedelta(days=WINDOW_DAYS)
    last_day = today - timedelta(days=1)
    weights = models.BodyweightMeasurement
    weight_dates = sorted(set(db.scalars(
        select(weights.date).where(weights.user_id == user_id, weights.date.between(first_day, last_day))
    )))

    meals_by_day = defaultdict(list)
    for meal in meals_in_window(db, user_id, first_day, last_day):
        meals_by_day[meal.date].append(meal)
    flags = models.NutritionDayConfirmation
    confirmations = {
        row.date: row for row in db.scalars(
            select(flags).where(flags.user_id == user_id, flags.date.between(first_day, last_day))
        )
    }

    complete_dates = set()
    usable_dates = set()
    incomplete_days = 0
    for day, flag in confirmations.items():
        meals = meals_by_day[day]
        state = completeness(flag, meals, meal_revision(meals))
        if state == "complete":
            complete_dates.add(day)
            recorded_kcal = sum(meal.food.calories * meal.quantity_g / 100 for meal in meals)
            if isfinite(recorded_kcal) and recorded_kcal > 0:
                usable_dates.add(day)
        elif state == "incomplete":
            incomplete_days += 1

    weeks = [
        {first_day + timedelta(days=offset + index) for index in range(7)}
        for offset in range(0, WINDOW_DAYS, 7)
    ]
    complete_weeks = [week & complete_dates for week in weeks]
    usable_weeks = [week & usable_dates for week in weeks]
    weight_days_by_week = [len(week.intersection(weight_dates)) for week in weeks]
    span = (weight_dates[-1] - weight_dates[0]).days if weight_dates else 0
    rules = []
    if min(weight_days_by_week) < 3 or span < 21:
        rules.append("WEIGHT_COVERAGE_REQUIRED")
    if any(len(week) < 6 or not any(day.weekday() >= 5 for day in week) for week in usable_weeks):
        rules.append("COMPLETE_INTAKE_COVERAGE_REQUIRED")

    return {
        "start_date": first_day,
        "end_date": last_day,
        "weight_days": len(weight_dates),
        "weight_span_days": span,
        "weight_days_by_week": weight_days_by_week,
        "complete_intake_days_by_week": [len(week) for week in complete_weeks],
        "complete_intake_days": len(complete_dates),
        "usable_intake_days": len(usable_dates),
        "usable_intake_days_by_week": [len(week) for week in usable_weeks],
        "incomplete_intake_days": incomplete_days,
        "unknown_intake_days": WINDOW_DAYS - len(complete_dates) - incomplete_days,
        "data_ready": not rules,
        "rule_codes": rules or ["HISTORY_COVERAGE_MET"],
        "rule_version": "0.2.0",
    }
