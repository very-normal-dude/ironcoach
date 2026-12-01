from datetime import date
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import select
from sqlalchemy.orm import Session
from app import models
from app.database import get_db
from app.deps import get_current_user
from app.services.intelligence.training_engine import SessionEvidence, recommend

router = APIRouter(prefix="/intelligence", tags=["intelligence"])

class ProgressionRequest(BaseModel):
    weight_kg: float = Field(gt=0, le=1000, allow_inf_nan=False)
    increment_kg: float = Field(gt=0, le=50, allow_inf_nan=False)
    target_min: int = Field(ge=1, le=30)
    target_max: int = Field(ge=1, le=30)
    working_sets: int = Field(ge=1, le=20)
    all_logged_sets_are_working_sets: bool = False
    technique_ok_in_both_sessions: bool = False
    rir_at_least_two_in_both_sessions: bool = False
    pain: bool = False

    @model_validator(mode="after")
    def validate_range(self):
        if self.target_min > self.target_max:
            raise ValueError("target_min must not exceed target_max")
        return self

class ProgressionResponse(BaseModel):
    decision: Literal["review", "insufficient_data", "maintain", "increase_weight"]
    triggered_rules: list[str]
    reason: str
    current_weight_kg: float
    recommended_weight_kg: float | None
    requires_user_approval: bool
    source: str
    rule_version: str

@router.post("/training/{exercise_id}", response_model=ProgressionResponse)
def training_progression(exercise_id: int, data: ProgressionRequest,
                         user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    exercise = db.get(models.Exercise, exercise_id)
    if exercise is None:
        raise HTTPException(404, "Exercise not found")
    if exercise.category != "strength" or exercise.equipment not in {"barbell", "dumbbell", "machine", "cable", "kettlebells", "e-z curl bar"}:
        raise HTTPException(422, "Only supported externally loaded strength exercises are eligible")
    sessions = db.execute(select(models.WorkoutSession.id, models.WorkoutSession.date)
        .join(models.WorkoutSet).where(models.WorkoutSession.user_id == user.id,
            models.WorkoutSet.exercise_id == exercise_id, models.WorkoutSession.date <= date.today())
        .distinct().order_by(models.WorkoutSession.date.desc(), models.WorkoutSession.id.desc()).limit(2)).all()
    history = []
    if data.all_logged_sets_are_working_sets and len(sessions) == 2 and sessions[0].date != sessions[1].date:
        for session in sessions:
            sets = db.scalars(select(models.WorkoutSet).where(models.WorkoutSet.session_id == session.id,
                models.WorkoutSet.exercise_id == exercise_id)).all()
            history.append(SessionEvidence(tuple(s.weight_kg for s in sets), tuple(s.reps for s in sets)))
    return recommend(history, weight=data.weight_kg, increment=data.increment_kg,
        target_min=data.target_min, target_max=data.target_max, working_sets=data.working_sets,
        technique_ok=data.technique_ok_in_both_sessions, rir_at_least_two=data.rir_at_least_two_in_both_sessions, pain=data.pain)


class RecordedProgressionRequest(BaseModel):
    weight_kg: float = Field(gt=0, le=1000, allow_inf_nan=False)
    increment_kg: float = Field(gt=0, le=50, allow_inf_nan=False)
    target_min: int = Field(ge=1, le=30)
    target_max: int = Field(ge=1, le=30)
    working_sets: int = Field(ge=1, le=20)

    @model_validator(mode="after")
    def validate_range(self):
        if self.target_min > self.target_max:
            raise ValueError("target_min must not exceed target_max")
        return self

@router.post('/training/{exercise_id}/recorded', response_model=ProgressionResponse)
def recorded_progression(exercise_id: int, data: RecordedProgressionRequest,
                         user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    from datetime import timedelta
    from app.services.intelligence.trends import LoggedSet, LoggedSession, assess
    exercise = db.get(models.Exercise, exercise_id)
    if exercise is None:
        raise HTTPException(404, 'Exercise not found')
    if exercise.category != 'strength' or exercise.equipment not in {'barbell','dumbbell','machine','cable','kettlebells','e-z curl bar'}:
        raise HTTPException(422, 'Only supported externally loaded strength exercises are eligible')
    today = date.today()
    sessions = db.execute(select(models.WorkoutSession.id, models.WorkoutSession.date)
        .join(models.WorkoutSet).where(models.WorkoutSession.user_id == user.id,
            models.WorkoutSet.exercise_id == exercise_id, models.WorkoutSession.date <= today,
            models.WorkoutSession.date >= today-timedelta(days=42))
        .distinct().order_by(models.WorkoutSession.date.desc(), models.WorkoutSession.id.desc()).limit(6)).all()
    history = []
    for session in sessions:
        sets = db.scalars(select(models.WorkoutSet).where(models.WorkoutSet.session_id == session.id,
            models.WorkoutSet.exercise_id == exercise_id)).all()
        history.append(LoggedSession(session.date, tuple(LoggedSet(s.weight_kg,s.reps,s.rir,s.set_type,s.technique_ok,s.pain_reported) for s in sets)))
    return assess(history, today=today, weight=data.weight_kg, increment=data.increment_kg,
        target_min=data.target_min, target_max=data.target_max, working_sets=data.working_sets)
