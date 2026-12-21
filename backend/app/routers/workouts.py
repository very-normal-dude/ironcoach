from collections import defaultdict
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services.catalog_ar import EXERCISES_AR
from app.services.one_rm import estimate_1rm

router = APIRouter(tags=["workouts"])


@router.get("/exercises", response_model=list[schemas.ExerciseOut])
def list_exercises(
    q: str | None = Query(default=None, max_length=100, description="search English or Arabic names"),
    muscle: str | None = Query(default=None, description="exact muscle_group, e.g. chest"),
    equipment: str | None = Query(default=None, description="exact equipment, e.g. barbell"),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    stmt = select(models.Exercise)
    if q and (query := q.strip()):
        arabic_ids = [
            source_id for source_id, translation in EXERCISES_AR.items()
            if query in translation["name"]
        ]
        stmt = stmt.where(or_(
            models.Exercise.name.icontains(query, autoescape=True),
            models.Exercise.source_id.in_(arabic_ids),
        ))
    if muscle:
        stmt = stmt.where(models.Exercise.muscle_group == muscle.lower())
    if equipment:
        stmt = stmt.where(models.Exercise.equipment == equipment.lower())
    stmt = stmt.order_by(models.Exercise.name).limit(limit).offset(offset)
    return db.scalars(stmt).all()


@router.get("/exercises/{exercise_id}", response_model=schemas.ExerciseDetail)
def get_exercise(exercise_id: int, db: Session = Depends(get_db)):
    exercise = db.get(models.Exercise, exercise_id)
    if exercise is None:
        raise HTTPException(status_code=404, detail="Exercise not found")
    return exercise


@router.get("/exercises/{exercise_id}/last-session", response_model=schemas.LastSessionOut)
def last_session(
    exercise_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Your sets from the most recent workout that included this exercise.
    The app uses this to pre-fill weights and reps."""
    if db.get(models.Exercise, exercise_id) is None:
        raise HTTPException(status_code=404, detail="Exercise not found")

    row = db.execute(
        select(models.WorkoutSession.id, models.WorkoutSession.date)
        .join(models.WorkoutSet, models.WorkoutSet.session_id == models.WorkoutSession.id)
        .where(
            models.WorkoutSession.user_id == user.id,
            models.WorkoutSet.exercise_id == exercise_id,
            models.WorkoutSession.date <= date.today(),
            models.WorkoutSet.set_type.is_distinct_from("warmup"),
        )
        .order_by(models.WorkoutSession.date.desc(), models.WorkoutSession.id.desc())
        .limit(1)
    ).first()
    if row is None:
        return schemas.LastSessionOut(date=None, sets=[])

    sets = db.scalars(
        select(models.WorkoutSet)
        .where(
            models.WorkoutSet.session_id == row.id,
            models.WorkoutSet.exercise_id == exercise_id,
            models.WorkoutSet.set_type.is_distinct_from("warmup"),
        )
        .order_by(models.WorkoutSet.id)
    ).all()
    return schemas.LastSessionOut(date=row.date, sets=sets)


@router.get("/tools/1rm", response_model=schemas.OneRMResult)
def calculate_1rm(
    weight_kg: float = Query(gt=0, le=1000),
    reps: int = Query(ge=1, le=30),
    formula: str = Query(default="epley", pattern="^(epley|brzycki)$"),
):
    """Quick calculator, no login needed."""
    value = estimate_1rm(weight_kg, reps, formula)
    return schemas.OneRMResult(
        weight_kg=weight_kg, reps=reps, formula=formula, estimated_1rm_kg=value
    )


def _refresh_records(db: Session, user_id: int, exercise_ids: set[int]) -> None:
    """Replay only affected exercises, preserving the first-session baseline."""
    db.flush()
    workout, lift = models.WorkoutSession, models.WorkoutSet
    rows = db.execute(
        select(lift, workout.id).join(workout, workout.id == lift.session_id)
        .where(workout.user_id == user_id, lift.exercise_id.in_(exercise_ids),
               workout.date <= date.today())
        .order_by(workout.date, workout.id, lift.id)
    )
    best = {}
    first = {}
    for item, session_id in rows:
        key = item.exercise_id
        if item.set_type == "warmup":
            item.is_pr = False
            continue
        baseline = first.setdefault(key, session_id)
        previous = best.get(key, 0)
        item.is_pr = session_id != baseline and item.estimated_1rm_kg > previous
        best[key] = max(previous, item.estimated_1rm_kg)


@router.post("/workouts", response_model=schemas.WorkoutOut, status_code=201)
def create_workout(
    data: schemas.WorkoutCreate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    exercise_ids = {s.exercise_id for s in data.sets}
    found = set(
        db.scalars(select(models.Exercise.id).where(models.Exercise.id.in_(exercise_ids))).all()
    )
    missing = exercise_ids - found
    if missing:
        raise HTTPException(status_code=404, detail=f"Unknown exercise id(s): {sorted(missing)}")

    session = models.WorkoutSession(
        user_id=user.id, date=data.date or date.today(), notes=data.notes
    )
    for s in data.sets:
        estimate = estimate_1rm(s.weight_kg, s.reps)
        session.sets.append(
            models.WorkoutSet(
                exercise_id=s.exercise_id,
                weight_kg=s.weight_kg,
                reps=s.reps,
                rir=s.rir,
                set_type=s.set_type,
                technique_ok=s.technique_ok,
                pain_reported=s.pain_reported,
                estimated_1rm_kg=estimate,
                is_pr=False,
            )
        )
    db.add(session)
    _refresh_records(db, user.id, exercise_ids)
    db.commit()
    db.refresh(session)
    return session


@router.get("/workouts", response_model=list[schemas.WorkoutOut])
def list_workouts(
    limit: int = Query(default=30, ge=1, le=200),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    stmt = (
        select(models.WorkoutSession)
        .where(models.WorkoutSession.user_id == user.id)
        .options(selectinload(models.WorkoutSession.sets))
        .order_by(models.WorkoutSession.date.desc(), models.WorkoutSession.id.desc())
        .limit(limit)
    )
    return db.scalars(stmt).all()


@router.delete("/workouts/{workout_id}", status_code=204)
def delete_workout(
    workout_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    session = db.get(models.WorkoutSession, workout_id)
    if session is None or session.user_id != user.id:
        raise HTTPException(status_code=404, detail="Workout not found")
    affected = {item.exercise_id for item in session.sets}
    db.delete(session)
    _refresh_records(db, user.id, affected)
    db.commit()


@router.get("/exercises/{exercise_id}/progress", response_model=list[schemas.OneRMPoint])
def exercise_progress(
    exercise_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Best estimated 1RM per day for one exercise. This feeds the progress chart."""
    rows = db.execute(
        select(models.WorkoutSession.date, models.WorkoutSet.estimated_1rm_kg)
        .join(models.WorkoutSet, models.WorkoutSet.session_id == models.WorkoutSession.id)
        .where(
            models.WorkoutSession.user_id == user.id,
            models.WorkoutSet.exercise_id == exercise_id,
            models.WorkoutSession.date <= date.today(),
            models.WorkoutSet.set_type.is_distinct_from("warmup"),
        )
    ).all()
    best_per_day: dict[date, float] = defaultdict(float)
    for day, one_rm in rows:
        best_per_day[day] = max(best_per_day[day], one_rm)
    return [
        schemas.OneRMPoint(date=day, best_estimated_1rm_kg=value)
        for day, value in sorted(best_per_day.items())
    ]
