from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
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
    if not llm.is_configured():
        return schemas.ChatOut(reply=coach.MOCK_CHAT_REPLY, is_mock=True)

    summary = coach.build_user_summary(user, db)
    ai_limits.count_request(user.id)
    messages = [{"role": "system", "content": coach.system_prompt(lang, summary)}]
    messages += [turn.model_dump() for turn in data.history[-MAX_HISTORY_TURNS:]]
    messages.append({"role": "user", "content": data.message})
    try:
        reply = llm.complete(messages, max_tokens=500)
    except llm.LLMError as error:
        raise HTTPException(status_code=error.status_code, detail=error.message)
    return schemas.ChatOut(reply=reply, is_mock=False)
