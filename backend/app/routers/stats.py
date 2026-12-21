from collections import defaultdict
from datetime import date, timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services.nutrition import daily_nutrition

router = APIRouter(prefix="/stats", tags=["stats"])


@router.get("/activity", response_model=list[schemas.ActivityDay])
def activity(
    days: int = Query(default=365, ge=1, le=730),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """One row per day you trained. Feeds the GitHub-style activity heatmap.
    Days with no training are simply missing (the app should treat them as zero)."""
    since = date.today() - timedelta(days=days - 1)
    rows = db.execute(
        select(
            models.WorkoutSession.date,
            models.WorkoutSession.id,
            models.WorkoutSet.weight_kg,
            models.WorkoutSet.reps,
        )
        .join(models.WorkoutSet, models.WorkoutSet.session_id == models.WorkoutSession.id)
        .where(models.WorkoutSession.user_id == user.id, models.WorkoutSession.date.between(since, date.today()))
    ).all()

    sessions: dict[date, set[int]] = defaultdict(set)
    sets: dict[date, int] = defaultdict(int)
    volume: dict[date, float] = defaultdict(float)
    for day, session_id, weight_kg, reps in rows:
        sessions[day].add(session_id)
        sets[day] += 1
        volume[day] += weight_kg * reps

    return [
        schemas.ActivityDay(
            date=day, workouts=len(sessions[day]), sets=sets[day], volume_kg=round(volume[day], 1)
        )
        for day in sorted(sessions)
    ]


@router.get("/muscle-volume", response_model=list[schemas.MuscleVolume])
def muscle_volume(
    days: int = Query(default=7, ge=1, le=90),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Sets and total volume per muscle group over the last N days (most trained first)."""
    since = date.today() - timedelta(days=days - 1)
    rows = db.execute(
        select(models.Exercise.muscle_group, models.WorkoutSet.weight_kg, models.WorkoutSet.reps)
        .join(models.WorkoutSet, models.WorkoutSet.exercise_id == models.Exercise.id)
        .join(models.WorkoutSession, models.WorkoutSession.id == models.WorkoutSet.session_id)
        .where(models.WorkoutSession.user_id == user.id, models.WorkoutSession.date.between(since, date.today()))
    ).all()

    sets: dict[str, int] = defaultdict(int)
    volume: dict[str, float] = defaultdict(float)
    for muscle, weight_kg, reps in rows:
        sets[muscle] += 1
        volume[muscle] += weight_kg * reps

    return sorted(
        (
            schemas.MuscleVolume(muscle_group=m, sets=sets[m], volume_kg=round(volume[m], 1))
            for m in sets
        ),
        key=lambda item: item.sets,
        reverse=True,
    )


@router.get("/nutrition", response_model=list[schemas.NutritionDay])
def nutrition(
    days: int = Query(default=7, ge=1, le=90),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Calories and macros per day for the last N days (today included). For the nutrition chart.
    Days with no meals logged are missing."""
    since = date.today() - timedelta(days=days - 1)
    totals = daily_nutrition(db, user.id, since)
    return [
        schemas.NutritionDay(date=day, **{k: v for k, v in totals[day].items()})
        for day in sorted(totals)
    ]
