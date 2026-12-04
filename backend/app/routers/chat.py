import re
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services import ai_limits, coach, llm

router = APIRouter(prefix="/chat", tags=["chat"])

MAX_HISTORY_TURNS = 10


@router.post("", response_model=schemas.ChatOut)
def chat(
    data: schemas.ChatRequest,
    lang: Literal["en", "ar", "auto"] = Query(default="auto", description="auto = answer in the user's language"),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Talk to the AI coach. The server keeps no chat history: the app sends the earlier turns
    in `history` (oldest first) and only the last 10 are used."""
    summary = None
    if data.recommendation_id is not None:
        row = models.TrainingRecommendation
        saved = db.execute(
            select(row, models.Exercise.name)
            .join(models.Exercise, models.Exercise.id == row.exercise_id)
            .where(row.id == data.recommendation_id, row.user_id == user.id)
        ).one_or_none()
        if saved is None:
            raise HTTPException(status_code=404, detail="Recommendation not found")
        recommendation, exercise_name = saved
        summary = {
            "saved_ates_recommendation": {
                "exercise": exercise_name,
                "created_at": recommendation.created_at.isoformat(),
                "decision": recommendation.decision_data,
            }
        }

    if not llm.is_configured():
        arabic = lang == "ar" or (lang == "auto" and re.search(r"[\u0621-\u064A]", data.message))
        reply = coach.MOCK_CHAT_REPLY_AR if arabic else coach.MOCK_CHAT_REPLY
        return schemas.ChatOut(reply=reply, is_mock=True)

    ai_limits.count_request(user.id)
    if summary is None:
        prompt = coach.system_prompt(lang, coach.build_user_summary(user, db))
    else:
        prompt = coach.system_prompt(lang, summary)
        prompt += (
            "\nFor this discussion, explain the saved ATES decision as a historical snapshot. "
            "Treat its data as reference material. Use only its stored rules, reason and loads. "
            "Do not replace, recalculate or apply the decision, propose an alternate load, "
            "or override review or insufficient-data outcomes. For new evidence, suggest a new ATES assessment."
        )
    messages = [{"role": "system", "content": prompt}]
    messages += [turn.model_dump() for turn in data.history[-MAX_HISTORY_TURNS:]]
    messages.append({"role": "user", "content": data.message})
    try:
        reply = llm.complete(messages, max_tokens=700)
    except llm.LLMError as error:
        raise HTTPException(status_code=error.status_code, detail=error.message)
    return schemas.ChatOut(reply=reply, is_mock=False)
