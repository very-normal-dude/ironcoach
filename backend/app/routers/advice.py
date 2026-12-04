from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services import ai_limits, coach, llm

router = APIRouter(prefix="/advice", tags=["advice"])


@router.post("", response_model=schemas.AdviceOut)
def get_advice(
    lang: Literal["en", "ar"] = Query(default="en", description="language of the advice"),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Coaching advice for the coming week, based on the last 14 days of training and meals.

    Without an AI provider configured (see .env) this returns demo text with is_mock = true."""
    summary = coach.build_user_summary(user, db)
    if not llm.is_configured():
        return schemas.AdviceOut(summary=summary, advice=coach.mock_advice(summary, lang), is_mock=True)

    ai_limits.count_request(user.id)
    messages = [
        {"role": "system", "content": coach.system_prompt(lang, summary)},
        {"role": "user", "content": coach.ADVICE_REQUEST},
    ]
    try:
        advice = llm.complete(messages, max_tokens=900)
    except llm.LLMError as error:
        raise HTTPException(status_code=error.status_code, detail=error.message)
    return schemas.AdviceOut(summary=summary, advice=advice, is_mock=False)
