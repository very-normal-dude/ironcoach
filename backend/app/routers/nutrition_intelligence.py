from fastapi import APIRouter, Depends, Response

from collections import defaultdict

from pydantic import StrictBool
from sqlalchemy import select

from app import models, schemas
from app.routers.nutrition_history import Account, Database
from app.services.nutrition_history import check_client_today, meals_in_window, completeness, meal_revision
from app.services.intelligence.adaptive_energy import AdaptivePreview, closed_window, infer
from app.deps import get_current_user
from app.services.intelligence.nutrition_engine import (
    InitialNutritionRequest,
    InitialNutritionResult,
    estimate_initial,
)

router = APIRouter(prefix="/intelligence/nutrition", tags=["intelligence"])


@router.post("/initial-estimate", response_model=InitialNutritionResult)
def initial_nutrition_estimate(
    data: InitialNutritionRequest,
    response: Response,
    user: models.User = Depends(get_current_user),
) -> InitialNutritionResult:
    """Preview an adult maintenance estimate from explicitly supplied inputs."""
    response.headers["Cache-Control"] = "no-store"
    return estimate_initial(data, profile_age=user.age)


class AdaptiveRequest(InitialNutritionRequest):
    today: schemas.WaterDate
    activity_stable: StrictBool | None = None


@router.post("/adaptive-estimate", response_model=AdaptivePreview)
def adaptive_estimate(data: AdaptiveRequest, response: Response, user: Account, db: Database):
    """Preview maintenance using the latest finished, non-overlapping 28-day block."""
    response.headers["Cache-Control"] = "no-store"
    check_client_today(data.today)
    initial = estimate_initial(data, profile_age=user.age)
    start, end = closed_window(data.today)
    weights, intake = defaultdict(list), {}
    if initial.estimated_maintenance_kcal_per_day is not None and data.activity_stable is True:
        model = models.BodyweightMeasurement
        for day, kg in db.execute(select(model.date, model.weight_kg).where(
            model.user_id == user.id, model.date.between(start, end)
        )):
            weights[day].append(kg)
        meals = defaultdict(list)
        for row in meals_in_window(db, user.id, start, end):
            meals[row.date].append(row)
        flags = models.NutritionDayConfirmation
        for flag in db.scalars(select(flags).where(
            flags.user_id == user.id, flags.date.between(start, end), flags.status == "complete"
        )):
            entries = meals[flag.date]
            if completeness(flag, entries, meal_revision(entries)) == "complete":
                intake[flag.date] = sum(m.food.calories * m.quantity_g / 100 for m in entries)
    return infer(initial, data.today, data.weight_kg, data.activity_stable, weights, intake)
