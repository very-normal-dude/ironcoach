from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user

router = APIRouter(prefix="/water", tags=["water"])


@router.get("", response_model=schemas.WaterDay)
def water_for_day(
    day: Annotated[schemas.WaterDate, Query(alias="date", description="Local calendar date (YYYY-MM-DD)")],
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List the user's glasses for one local calendar day, newest first."""
    entries = db.scalars(
        select(models.WaterEntry)
        .where(models.WaterEntry.user_id == user.id, models.WaterEntry.date == day)
        .order_by(models.WaterEntry.id.desc())
    ).all()
    return schemas.WaterDay(
        date=day,
        goal_ml=user.water_goal_ml,
        total_ml=sum(entry.amount_ml for entry in entries),
        entries=[schemas.WaterEntryOut.model_validate(entry) for entry in entries],
    )


@router.post("/entries", response_model=schemas.WaterEntryOut, status_code=201)
def log_water(
    data: schemas.WaterCreate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Log water on the supplied local calendar date."""
    entry = models.WaterEntry(user_id=user.id, date=data.date, amount_ml=data.amount_ml)
    db.add(entry)
    db.commit()
    db.refresh(entry)
    return entry


@router.patch("/goal", response_model=schemas.WaterGoal)
def update_water_goal(
    data: schemas.WaterGoal,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Set the user's recurring daily goal."""
    user.water_goal_ml = data.goal_ml
    db.commit()
    return data


@router.delete("/entries/{entry_id}", status_code=204)
def remove_water(
    entry_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    result = db.execute(
        delete(models.WaterEntry)
        .where(models.WaterEntry.id == entry_id, models.WaterEntry.user_id == user.id)
    )
    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="Water entry not found")
    db.commit()
