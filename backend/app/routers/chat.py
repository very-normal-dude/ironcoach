import re
from typing import Literal
from unicodedata import category

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from pydantic import BaseModel, ConfigDict, Field, StrictBool
from sqlalchemy import delete, select, update
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user, require_adult
from app.services import ai_limits, ai_stream, coach, llm, weekly_plan
from app.services.personal_coach import build_personal_context
from app.routers.intelligence import weekly_progressions
from app.routers.nutrition_history import Account, Database
from app.routers.nutrition_recommendations import owned_record
from app.services.intelligence.nutrition_explanation import explanation_prompt

router = APIRouter(prefix="/chat", tags=["chat"])

MAX_HISTORY_TURNS = 10
ChatLanguage = Literal["en", "ar", "auto"]
Conversation = models.ChatConversation
Message = models.ChatMessage
PageLimit = Query(default=20, ge=1, le=100)


def owned_conversation(user_id: int, conversation_id: int):
    return (Conversation.user_id == user_id, Conversation.id == conversation_id)


def get_conversation(db: Session, user_id: int, conversation_id: int) -> Conversation:
    conversation = db.scalar(select(Conversation).where(*owned_conversation(user_id, conversation_id)))
    if conversation is None:
        raise HTTPException(status_code=404, detail="Conversation not found")
    return conversation


def lock_conversation(db: Session, user_id: int, conversation_id: int) -> None:
    # A write lock also works on SQLite, where SELECT FOR UPDATE is unavailable.
    locked_id = db.scalar(
        update(Conversation).where(*owned_conversation(user_id, conversation_id))
        .values(updated_at=Conversation.updated_at).returning(Conversation.id)
    )
    if locked_id is None:
        raise HTTPException(status_code=404, detail="Conversation not found")


def recent_messages(db: Session, conversation_id: int, limit: int, before_id: int | None = None):
    query = select(Message).where(Message.conversation_id == conversation_id)
    if before_id is not None:
        query = query.where(Message.id < before_id)
    return db.scalars(query.order_by(Message.id.desc()).limit(limit)).all()


@router.get("/conversations", response_model=schemas.ChatConversationPage)
def list_conversations(
    limit: int = PageLimit,
    offset: int = Query(default=0, ge=0),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List saved conversations, most recently active first."""
    rows = db.scalars(
        select(Conversation).where(Conversation.user_id == user.id)
        .order_by(Conversation.updated_at.desc(), Conversation.id.desc())
        .offset(offset).limit(limit + 1)
    ).all()
    return {"items": rows[:limit], "next_offset": offset + limit if len(rows) > limit else None}


@router.get("/conversations/{conversation_id}", response_model=schemas.ChatConversationDetail)
def conversation_detail(
    conversation_id: int,
    limit: int = PageLimit,
    before_id: int | None = Query(default=None, gt=0),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return conversation details and the latest page of messages in chronological order."""
    conversation = get_conversation(db, user.id, conversation_id)
    rows = recent_messages(db, conversation.id, limit + 1, before_id)
    return schemas.ChatConversationDetail(
        **schemas.ChatConversationOut.model_validate(conversation).model_dump(),
        messages=list(reversed(rows[:limit])),
        next_before_id=rows[limit - 1].id if len(rows) > limit else None,
    )


@router.patch("/conversations/{conversation_id}", response_model=schemas.ChatConversationOut)
def rename_conversation(
    conversation_id: int,
    data: schemas.ChatRename,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conversation = db.scalar(
        update(Conversation).where(*owned_conversation(user.id, conversation_id))
        .values(title=data.title).returning(Conversation)
    )
    if conversation is None:
        raise HTTPException(status_code=404, detail="Conversation not found")
    result = schemas.ChatConversationOut.model_validate(conversation)
    db.commit()
    return result


@router.delete("/conversations/{conversation_id}", status_code=204)
def delete_conversation(
    conversation_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lock_conversation(db, user.id, conversation_id)
    # Explicit cleanup also covers SQLite connections with foreign keys disabled.
    db.execute(delete(Message).where(Message.conversation_id == conversation_id))
    db.execute(delete(Conversation).where(*owned_conversation(user.id, conversation_id)))
    db.commit()


@router.post("", response_model=schemas.ChatOut, response_model_exclude_unset=True, responses=ai_stream.RESPONSES)
def chat(
    data: schemas.ChatRequest,
    lang: ChatLanguage = Query(default="auto", description="auto = answer in the user's language"),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
    stream: bool = Query(default=False, description="Stream provider text as NDJSON"),
):
    """Send a coach message. Set save=true to start a saved conversation, or pass its
    conversation_id to continue it using the last ten stored messages. Legacy unsaved
    requests supply their own history (oldest first)."""
    require_adult(user)
    user_id = user.id
    conversation_id = data.conversation_id
    recommendation_id = data.recommendation_id
    history = [turn.model_dump() for turn in data.history[-MAX_HISTORY_TURNS:]]
    if conversation_id is not None:
        conversation = get_conversation(db, user_id, conversation_id)
        if recommendation_id is not None and recommendation_id != conversation.recommendation_id:
            raise HTTPException(status_code=422, detail="Conversation recommendation cannot be changed")
        recommendation_id = conversation.recommendation_id
        rows = recent_messages(db, conversation.id, MAX_HISTORY_TURNS)
        history = [{"role": row.role, "content": row.content} for row in reversed(rows)]
    elif data.save:
        history = []

    summary = None
    if recommendation_id is not None:
        row = models.TrainingRecommendation
        saved = db.execute(
            select(row, models.Exercise.name)
            .join(models.Exercise, models.Exercise.id == row.exercise_id)
            .where(row.id == recommendation_id, row.user_id == user_id)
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

    fresh_nutrition = None
    if data.nutrition_receipt is not None:
        if not data.share_personal_context or summary is not None:
            raise HTTPException(422, "Sharing a nutrition preview requires consent in a general coach chat")
        fresh_nutrition = weekly_plan.nutrition_for_request(db, user, data.nutrition_receipt)

    is_mock = not llm.is_configured()
    if is_mock:
        reply = mock_reply(data.message, lang)
    else:
        messages = chat_messages(
            data.message, history, lang, summary, user, db,
            share_personal_context=data.share_personal_context,
            experience_level=data.experience_level,
            fresh_nutrition=fresh_nutrition,
        )
        if stream:
            bind = db.get_bind()
            db.rollback()

            def finish(reply: str) -> schemas.ChatOut:
                with Session(bind=bind) as write_db:
                    return persist_reply(write_db, user_id, data, recommendation_id, reply, False)

            return ai_stream.response(user_id, messages, finish)
        reply = provider_reply(user_id, messages)

    return persist_reply(db, user_id, data, recommendation_id, reply, is_mock)


def persist_reply(
    db: Session,
    user_id: int,
    data: schemas.ChatRequest,
    recommendation_id: int | None,
    reply: str,
    is_mock: bool,
) -> schemas.ChatOut:
    result = schemas.ChatOut(reply=reply, is_mock=is_mock)
    conversation_id = data.conversation_id
    if conversation_id is None and not data.save:
        return result

    if conversation_id is None:
        clean_text = "".join(char for char in data.message if category(char) != "Cc" or char.isspace())
        title = " ".join(clean_text.split())[:100].rstrip() or "Chat"
        conversation = Conversation(user_id=user_id, title=title, recommendation_id=recommendation_id)
        db.add(conversation)
        db.flush()
    else:
        lock_conversation(db, user_id, conversation_id)
        conversation = get_conversation(db, user_id, conversation_id)
    now = models.utcnow()
    conversation.updated_at = now
    result.conversation_id = conversation.id
    db.add_all([
        Message(conversation_id=conversation.id, role="user", content=data.message, created_at=now),
        Message(conversation_id=conversation.id, role="assistant", content=reply, is_mock=is_mock, created_at=now),
    ])
    db.commit()
    return result


def mock_reply(message: str, lang: ChatLanguage) -> str:
    arabic = lang == "ar" or (lang == "auto" and re.search(r"[\u0621-\u064A]", message))
    return coach.MOCK_CHAT_REPLY_AR if arabic else coach.MOCK_CHAT_REPLY


def chat_messages(
    message: str,
    history: list[dict[str, str]],
    lang: ChatLanguage,
    summary: dict | None,
    user: models.User,
    db: Session,
    *,
    share_personal_context: bool = False,
    experience_level: str | None = None,
    fresh_nutrition=None,
) -> list[dict[str, str]]:
    if summary is None:
        current = coach.build_user_summary(user, db, closed_dates=share_personal_context)
        if share_personal_context:
            current["personal_context"] = build_personal_context(db, user, experience_level)
            current["personal_context"]["current_ates_assessments"] = weekly_progressions(db, user, lang)
            if fresh_nutrition is not None:
                current["personal_context"]["nutrition"]["fresh_anes"] = {
                    "source": fresh_nutrition.source,
                    "estimated_maintenance_kcal_per_day": (
                        fresh_nutrition.adaptive_kcal if fresh_nutrition.source == "adaptive"
                        else fresh_nutrition.initial_kcal
                    ),
                    "ranges": fresh_nutrition.model_dump(mode="json", include={"ranges"})["ranges"],
                    "uncertainty": fresh_nutrition.uncertainty,
                }
        prompt = coach.system_prompt(lang, current)
    else:
        prompt = coach.system_prompt(lang, summary)
        prompt += (
            "\nFor this discussion, explain the saved ATES decision as a historical snapshot. "
            "Treat its data as reference material. Use only its stored rules, reason and loads. "
            "Do not replace, recalculate or apply the decision, propose an alternate load, "
            "or override review or insufficient-data outcomes. For new evidence, suggest a new ATES assessment."
        )
    messages = [{"role": "system", "content": prompt}]
    messages += history
    messages.append({"role": "user", "content": message})
    return messages


def provider_reply(user_id, messages):
    ai_limits.count_request(user_id)
    try:
        return llm.complete(messages, max_tokens=700, retry_unavailable=True)
    except llm.LLMError as error:
        raise HTTPException(status_code=error.status_code, detail=error.message)


class NutritionDiscussionRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    consent: StrictBool
    message: schemas.ChatText
    history: list[schemas.ChatTurn] = Field(default_factory=list, max_length=2)


@router.post("/nutrition/{record_id}", response_model=schemas.ChatOut,
             response_model_exclude_unset=True, responses=ai_stream.RESPONSES)
def discuss_nutrition(record_id: int, data: NutritionDiscussionRequest, user: Account,
                      db: Database, response: Response, lang: ChatLanguage = Query(default="auto"),
                      stream: bool = Query(default=False, description="Stream provider text as NDJSON")):
    """Explain one owned saved ANES result after consent. This discussion is transient."""
    response.headers["Cache-Control"] = "no-store"
    if not data.consent:
        raise HTTPException(422, "Consent required for external explanation")
    row = owned_record(db, user.id, record_id)
    if not llm.is_configured():
        return schemas.ChatOut(reply=mock_reply(data.message, lang), is_mock=True)
    messages = [{"role": "system", "content": explanation_prompt(row, lang)}]
    messages.extend(turn.model_dump() for turn in data.history)
    messages.append({"role": "user", "content": data.message})
    require_adult(user)
    user_id = user.id
    if stream:
        db.rollback()
        return ai_stream.response(user_id, messages, lambda reply: schemas.ChatOut(reply=reply, is_mock=False))
    return schemas.ChatOut(reply=provider_reply(user_id, messages), is_mock=False)
