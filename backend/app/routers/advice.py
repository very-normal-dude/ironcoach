from datetime import date, timedelta
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from pydantic import BaseModel, ConfigDict, Field, StrictBool, model_validator
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user, require_adult
from app.services import ai_limits, ai_stream, coach, llm, weekly_plan
from app.routers.intelligence import weekly_progressions
from app.routers.nutrition_history import Account

router = APIRouter(prefix="/advice", tags=["advice"])

DAILY_COPY = {
    "get_started": {
        "en": ("Start your log", "Log your next workout or meal to help the coach personalize your daily card."),
        "ar": ("ابدأ بتسجيل نشاطك", "سجّل تمرينك أو وجبتك القادمة ليتمكن المدرب من تخصيص توصيتك اليومية."),
    },
    "log_workout": {
        "en": ("Keep your training log current", "If you train today, log your sets, reps and weights after the session."),
        "ar": ("حدّث سجل تمارينك", "إذا تمرّنت اليوم، سجّل المجموعات والتكرارات والأوزان بعد الحصة."),
    },
    "log_meal": {
        "en": ("Record a meal", "Log your next meal and the amount you ate to keep your nutrition record up to date."),
        "ar": ("سجّل وجبة", "سجّل وجبتك القادمة والكمية التي تناولتها لتحديث سجل التغذية."),
    },
    "review_day": {
        "en": ("Review today's logs", "You logged training and food today. Check that the sets and portions reflect what you did."),
        "ar": ("راجع سجل اليوم", "سجّلت تمرينًا وطعامًا اليوم. تأكّد من أن المجموعات والكميات تعكس ما تمرّنت عليه وتناولته."),
    },
}


def choose_daily_kind(db: Session, user_id: int, today: date) -> schemas.DailyRecommendationKind:
    def has_entries(model, since):
        return select(model.id).where(model.user_id == user_id, model.date.between(since, today)).exists()

    since = today - timedelta(days=13)
    workout_today, meal_today, recent_workout, recent_meal = db.execute(select(
        has_entries(models.WorkoutSession, today),
        has_entries(models.MealLog, today),
        has_entries(models.WorkoutSession, since),
        has_entries(models.MealLog, since),
    )).one()
    if not (recent_workout or recent_meal):
        return "get_started"
    if not workout_today and (meal_today or (recent_meal and not recent_workout)):
        return "log_workout"
    if not meal_today:
        return "log_meal"
    return "review_day"


@router.get("/daily", response_model=schemas.DailyRecommendationOut)
def get_daily_recommendation(
    response: Response,
    lang: Literal["en", "ar"] = Query(default="en"),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return one rules-based recommendation per user and UTC date, localized on read."""
    response.headers["Cache-Control"] = "private, no-store"
    today = models.utcnow().date()
    key = (user.id, today)
    saved = db.get(models.DailyRecommendation, key)
    if saved is None:
        kind = choose_daily_kind(db, user.id, today)
        db.add(models.DailyRecommendation(user_id=user.id, date=today, kind=kind))
        try:
            db.commit()
        except IntegrityError:
            # Another request may have saved the same user's recommendation first.
            db.rollback()
            saved = db.get(models.DailyRecommendation, key)
            if saved is None:
                raise
    if saved is not None:
        kind = saved.kind
    title, recommendation = DAILY_COPY[kind][lang]
    return schemas.DailyRecommendationOut(date=today, kind=kind, title=title, recommendation=recommendation)


class WeeklyRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    mode: Literal["weekly"]
    nutrition_receipt: str | None = Field(default=None, min_length=1, max_length=8192)
    consent: StrictBool = False

    @model_validator(mode="after")
    def check_consent(self):
        if self.consent != (self.nutrition_receipt is not None):
            raise ValueError("Sharing a nutrition preview requires both a receipt and explicit consent")
        return self


@router.post("", response_model=schemas.AdviceOut, responses=ai_stream.RESPONSES)
def get_advice(
    response: Response,
    user: Account,
    data: WeeklyRequest | None = None,
    lang: Literal["en", "ar"] = Query(default="en", description="language of the advice"),
    db: Session = Depends(get_db),
    stream: bool = Query(default=False, description="Stream provider text as NDJSON"),
):
    """Coaching advice for the coming week, based on the last 14 days of training and meals.

    With mode=weekly, recompute ATES from recorded sets and optionally include a signed,
    consented ANES preview. The provider may prioritise actions but cannot change results.
    Omit the request body for the original advice and streaming behaviour.
    """
    response.headers["Cache-Control"] = "private, no-store"
    if data is not None:
        nutrition = weekly_plan.nutrition_for_request(db, user, data.nutrition_receipt)
        training = weekly_progressions(db, user, lang)
        summary = coach.build_user_summary(user, db, closed_dates=True)
        result = weekly_plan.compose(user, summary, training, nutrition, lang)
        if stream and not result.is_mock:
            return ai_stream.validated_advice(result)
        return result
    summary = coach.build_user_summary(user, db)
    if not llm.is_configured():
        return schemas.AdviceOut(summary=summary, advice=coach.mock_advice(summary, lang), is_mock=True)

    messages = [
        {"role": "system", "content": coach.system_prompt(lang, summary)},
        {"role": "user", "content": coach.ADVICE_REQUEST},
    ]
    require_adult(user)
    user_id = user.id
    if stream:
        db.rollback()
        return ai_stream.response(
            user_id,
            messages,
            lambda advice: schemas.AdviceOut(summary=summary, advice=advice, is_mock=False),
            max_tokens=900,
        )
    ai_limits.count_request(user_id)
    try:
        advice = llm.complete(messages, max_tokens=900, retry_unavailable=True)
    except llm.LLMError as error:
        raise HTTPException(status_code=error.status_code, detail=error.message)
    return schemas.AdviceOut(summary=summary, advice=advice, is_mock=False)
