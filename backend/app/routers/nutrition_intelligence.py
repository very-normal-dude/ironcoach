from collections import defaultdict
from datetime import timedelta

from fastapi import APIRouter, Response

from pydantic import StrictBool
from sqlalchemy import select

from app import models, schemas
from app.routers.nutrition_history import Account, Database
from app.services.nutrition_history import check_client_today, meals_in_window, completeness, meal_revision
from app.services.intelligence.adaptive_energy import AdaptivePreview, closed_window, infer
from app.services.intelligence.macronutrients import Goal, MacroPreview, recommend
from app.services.nutrition import FIELDS, macros_for
from app.services.intelligence.nutrition_snapshot import PREVIEW_RESPONSES, attach_receipt
from app.services.intelligence.nutrition_engine import (
    InitialNutritionRequest,
    InitialNutritionResult,
    estimate_initial,
)

router = APIRouter(prefix="/intelligence/nutrition", tags=["intelligence"])


@router.post("/initial-estimate", response_model=InitialNutritionResult, responses=PREVIEW_RESPONSES)
def initial_nutrition_estimate(
    data: InitialNutritionRequest,
    response: Response,
    user: Account,
) -> InitialNutritionResult:
    """Preview an adult maintenance estimate from explicitly supplied inputs."""
    response.headers["Cache-Control"] = "no-store"
    return attach_receipt(response, user.id, estimate_initial(data, profile_age=user.age))


class AdaptiveRequest(InitialNutritionRequest):
    today: schemas.WaterDate
    activity_stable: StrictBool | None = None


def confirmed_meals(db, user_id, start, end):
    grouped = defaultdict(list)
    for meal in meals_in_window(db, user_id, start, end):
        grouped[meal.date].append(meal)
    flags = models.NutritionDayConfirmation
    for flag in db.scalars(select(flags).where(
        flags.user_id == user_id, flags.date.between(start, end), flags.status == "complete"
    )):
        entries = grouped[flag.date]
        if completeness(flag, entries, meal_revision(entries)) == "complete":
            yield flag.date, entries


@router.post("/adaptive-estimate", response_model=AdaptivePreview, responses=PREVIEW_RESPONSES)
def adaptive_estimate(data: AdaptiveRequest, response: Response, user: Account, db: Database):
    """Preview maintenance using the latest finished, non-overlapping 28-day block."""
    response.headers["Cache-Control"] = "no-store"
    check_client_today(data.today)
    return attach_receipt(response, user.id, maintenance_preview(data, user, db))


def maintenance_preview(data, user, db):
    initial = estimate_initial(data, profile_age=user.age)
    start, end = closed_window(data.today)
    weights, intake = defaultdict(list), {}
    if initial.estimated_maintenance_kcal_per_day is not None and data.activity_stable is True:
        model = models.BodyweightMeasurement
        for day, kg in db.execute(select(model.date, model.weight_kg).where(
            model.user_id == user.id, model.date.between(start, end)
        )):
            weights[day].append(kg)
        for day, entries in confirmed_meals(db, user.id, start, end):
            intake[day] = sum(m.food.calories * m.quantity_g / 100 for m in entries)
    return infer(initial, data.today, data.weight_kg, data.activity_stable, weights, intake)


class MacroRequest(AdaptiveRequest):
    goal: Goal | None = None
    resistance_training: StrictBool | None = None


@router.post("/macronutrients", response_model=MacroPreview, responses=PREVIEW_RESPONSES)
def macronutrient_preview(data: MacroRequest, response: Response, user: Account, db: Database):
    """Preview maintenance-based macro ranges and compare confirmed intake days."""
    response.headers["Cache-Control"] = "no-store"
    check_client_today(data.today)
    maintenance = maintenance_preview(data, user, db)
    days = {}
    if (maintenance.initial.estimated_maintenance_kcal_per_day is not None
            and data.goal is not None and data.resistance_training is not None):
        start = data.today - timedelta(days=14)
        end = data.today - timedelta(days=1)
        for day, meals in confirmed_meals(db, user.id, start, end):
            portions = [macros_for(meal.food, meal.quantity_g) for meal in meals]
            days[day] = {key: round(sum(row[key] for row in portions), 1) for key in FIELDS}
    result = recommend(maintenance, data.today, data.weight_kg, data.goal, data.resistance_training, days)
    return attach_receipt(response, user.id, result)
