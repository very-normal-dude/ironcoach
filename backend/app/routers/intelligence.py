from datetime import date
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import select, func
from sqlalchemy.orm import Session
from app import models
from app.database import get_db
from app.deps import get_current_user
from app.services.intelligence.training_engine import SessionEvidence, recommend

router = APIRouter(prefix="/intelligence", tags=["intelligence"])

class ProgressionRequest(BaseModel):
    weight_kg: float = Field(strict=True, gt=0, le=1000, allow_inf_nan=False)
    increment_kg: float = Field(strict=True, gt=0, le=50, allow_inf_nan=False)
    target_min: int = Field(strict=True, ge=1, le=30)
    target_max: int = Field(strict=True, ge=1, le=30)
    working_sets: int = Field(strict=True, ge=1, le=20)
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
    weight_kg: float = Field(strict=True, gt=0, le=1000, allow_inf_nan=False)
    increment_kg: float = Field(strict=True, gt=0, le=50, allow_inf_nan=False)
    target_min: int = Field(strict=True, ge=1, le=30)
    target_max: int = Field(strict=True, ge=1, le=30)
    working_sets: int = Field(strict=True, ge=1, le=20)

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



from datetime import datetime, timezone
from sqlalchemy import update


class RecommendationRecord(BaseModel):
    id: int
    exercise_id: int
    request: RecordedProgressionRequest
    recommendation: ProgressionResponse
    created_at: datetime
    feedback: Literal["accepted", "rejected"] | None
    feedback_at: datetime | None


class RecommendationFeedback(BaseModel):
    feedback: Literal["accepted", "rejected"]


def weekly_progressions(db, user, lang):
    """Use the latest targets per exercise, never replay a stored decision."""
    record = models.TrainingRecommendation
    latest = select(func.max(record.id)).where(record.user_id == user.id).group_by(record.exercise_id)
    rows = db.execute(
        select(record, models.Exercise)
        .join(models.Exercise, record.exercise_id == models.Exercise.id)
        .where(record.id.in_(latest), record.feedback.is_distinct_from("rejected"))
        .order_by(record.id.desc()).limit(3)
    ).all()
    results = []
    for row, exercise in rows:
        targets = RecordedProgressionRequest.model_validate(row.request_data)
        try:
            assessment = recorded_progression(exercise.id, targets, user, db)
        except HTTPException as exc:
            if exc.status_code != 422:
                raise
            continue
        name = (exercise.name_ar or exercise.name) if lang == "ar" else exercise.name
        results.append({"exercise": name, **assessment})
    return results


def as_record(row: models.TrainingRecommendation) -> RecommendationRecord:
    # SQLite does not retain timezone offsets; timestamps are written in UTC.
    def utc(value):
        return value.replace(tzinfo=timezone.utc) if value is not None and value.tzinfo is None else value
    return RecommendationRecord(id=row.id, exercise_id=row.exercise_id,
        request=row.request_data, recommendation=row.decision_data,
        created_at=utc(row.created_at), feedback=row.feedback, feedback_at=utc(row.feedback_at))


@router.post("/training/{exercise_id}/recommendations", response_model=RecommendationRecord, status_code=201)
def save_recommendation(exercise_id: int, data: RecordedProgressionRequest,
                        user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    # Reuse the server-side inference engine. Never accept a client-supplied decision.
    decision = recorded_progression(exercise_id, data, user=user, db=db)
    snapshot = ProgressionResponse.model_validate(decision).model_dump(mode="json")
    row = models.TrainingRecommendation(user_id=user.id, exercise_id=exercise_id,
        request_data=data.model_dump(mode="json"), decision_data=snapshot)
    db.add(row)
    db.commit()
    db.refresh(row)
    return as_record(row)


@router.get("/recommendations", response_model=list[RecommendationRecord])
def list_recommendations(exercise_id: int | None = None, limit: int = 20, before_id: int | None = None,
                         user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    if not 1 <= limit <= 100 or (before_id is not None and before_id < 1):
        raise HTTPException(422, "Invalid pagination")
    model = models.TrainingRecommendation
    query = select(model).where(model.user_id == user.id)
    if exercise_id is not None:
        query = query.where(model.exercise_id == exercise_id)
    if before_id is not None:
        query = query.where(model.id < before_id)
    return [as_record(row) for row in db.scalars(query.order_by(model.id.desc()).limit(limit)).all()]


@router.patch("/recommendations/{recommendation_id}/feedback", response_model=RecommendationRecord)
def record_feedback(recommendation_id: int, data: RecommendationFeedback,
                    user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    model = models.TrainingRecommendation
    owned = (model.id == recommendation_id, model.user_id == user.id)
    # Conditional update makes first feedback atomic, even with concurrent requests.
    db.execute(update(model).where(*owned, model.feedback.is_(None)).values(
        feedback=data.feedback, feedback_at=datetime.now(timezone.utc)))
    db.commit()
    row = db.scalar(select(model).where(*owned))
    if row is None:
        raise HTTPException(404, "Recommendation not found")
    if row.feedback != data.feedback:
        raise HTTPException(409, "Feedback has already been recorded")
    return as_record(row)
