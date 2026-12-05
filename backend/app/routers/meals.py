from datetime import date as date_type

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services.nutrition import FIELDS, macros_for

from app.services.nutrition_history import (
    completeness, invalidate_complete, lock_account, meal_revision, meals_in_window,
)

router = APIRouter(tags=["meals"])


def meal_to_out(meal: models.MealLog) -> schemas.MealLogOut:
    return schemas.MealLogOut(
        id=meal.id,
        date=meal.date,
        meal_type=meal.meal_type,
        quantity_g=meal.quantity_g,
        food=meal.food,
        nutrition=macros_for(meal.food, meal.quantity_g),
    )


@router.post("/meals", response_model=schemas.MealLogOut, status_code=201)
def log_meal(
    data: schemas.MealCreate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lock_account(db, user.id)
    food = db.get(models.Food, data.food_id)
    if food is None or food.owner_user_id not in (None, user.id):
        raise HTTPException(status_code=404, detail="Food not found")
    meal = models.MealLog(
        user_id=user.id,
        food_id=food.id,
        quantity_g=data.quantity_g,
        date=data.date or date_type.today(),
        meal_type=data.meal_type,
    )
    db.add(meal)
    invalidate_complete(db, user.id, meal.date)
    db.commit()
    db.refresh(meal)
    return meal_to_out(meal)


@router.get("/meals", response_model=schemas.DayMealsOut)
def meals_for_day(
    response: Response,
    day: date_type | None = Query(default=None, alias="date", description="YYYY-MM-DD, default today"),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Everything you ate on one day, plus the day's totals. This is the 'Today' screen."""
    day = day or date_type.today()
    meals = meals_in_window(db, user.id, day, day)
    entries = [meal_to_out(meal) for meal in meals]
    totals = {f: round(sum(getattr(entry.nutrition, f) for entry in entries), 1) for f in FIELDS}
    revision = meal_revision(meals)
    flag = db.get(models.NutritionDayConfirmation, (user.id, day))
    response.headers["Cache-Control"] = "no-store"
    return schemas.DayMealsOut(
        date=day, totals=schemas.Macros(**totals), entries=entries,
        completeness=completeness(flag, meals, revision), meal_revision=revision,
    )


@router.put("/meals/{meal_id}", response_model=schemas.MealLogOut)
def replace_meal(
    meal_id: int,
    data: schemas.MealCreate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lock_account(db, user.id)
    meal = db.get(models.MealLog, meal_id)
    if meal is None or meal.user_id != user.id:
        raise HTTPException(status_code=404, detail="Meal not found")
    food = db.get(models.Food, data.food_id)
    if food is None or food.owner_user_id not in (None, user.id):
        raise HTTPException(status_code=404, detail="Food not found")
    previous_day = meal.date
    meal.food = food
    meal.quantity_g = data.quantity_g
    meal.meal_type = data.meal_type
    meal.date = data.date or previous_day
    invalidate_complete(db, user.id, previous_day, meal.date)
    db.commit()
    return meal_to_out(meal)


@router.delete("/meals/{meal_id}", status_code=204)
def delete_meal(
    meal_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lock_account(db, user.id)
    meal = db.get(models.MealLog, meal_id)
    if meal is None or meal.user_id != user.id:
        raise HTTPException(status_code=404, detail="Meal not found")
    invalidate_complete(db, user.id, meal.date)
    db.delete(meal)
    db.commit()
