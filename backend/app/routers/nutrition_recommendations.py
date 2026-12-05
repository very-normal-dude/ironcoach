from datetime import datetime, timezone
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import delete, select, update

from app.models import NutritionRecommendation as Record
from app.routers.nutrition_history import Account, Database
from app.services.intelligence.nutrition_snapshot import NutritionSnapshot, read_receipt
from app.services.nutrition_history import lock_account


def private_response(response: Response):
    response.headers["Cache-Control"] = "no-store"


router = APIRouter(prefix="/intelligence/nutrition/recommendations", tags=["nutrition history"],
                   dependencies=[Depends(private_response)])
Feedback = Literal["accepted", "rejected"]


class NutritionSave(BaseModel):
    model_config = ConfigDict(extra="forbid")
    receipt: str = Field(min_length=1, max_length=8192)


class NutritionFeedback(BaseModel):
    model_config = ConfigDict(extra="forbid")
    feedback: Feedback


class SavedNutrition(BaseModel):
    id: int
    created_at: datetime
    previewed_at: datetime
    snapshot: NutritionSnapshot
    feedback: Feedback | None
    feedback_at: datetime | None


def as_record(row):
    # SQLite stores DateTime without an offset. All writes here use UTC.
    return SavedNutrition(id=row.id, created_at=row.created_at.replace(tzinfo=timezone.utc),
                          previewed_at=row.previewed_at.replace(tzinfo=timezone.utc),
                          snapshot=row.snapshot, feedback=row.feedback,
                          feedback_at=row.feedback_at.replace(tzinfo=timezone.utc) if row.feedback_at else None)


def owned_record(db, user_id, record_id):
    row = db.scalar(select(Record).where(Record.user_id == user_id, Record.id == record_id,
                                         Record.snapshot.is_not(None)))
    if row is None:
        raise HTTPException(404, "Recommendation not found")
    return row


def purge_expired_markers(db, user_id, now):
    db.execute(delete(Record).where(Record.user_id == user_id, Record.snapshot.is_(None),
                                    Record.expires_at <= now))


@router.post("", response_model=SavedNutrition)
def save(data: NutritionSave, user: Account, db: Database):
    claims = read_receipt(data.receipt, user.id)
    lock_account(db, user.id)
    now = int(datetime.now(timezone.utc).timestamp())
    if claims["exp"] <= now:
        raise HTTPException(410, "Preview expired")
    purge_expired_markers(db, user.id, now)
    row = db.scalar(select(Record).where(Record.user_id == user.id, Record.receipt_id == claims["jti"]))
    if row is None:
        if user.age is not None and user.age < 19:
            raise HTTPException(409, "Preview no longer eligible")
        row = Record(user_id=user.id, receipt_id=claims["jti"], expires_at=claims["exp"],
                     previewed_at=datetime.fromtimestamp(claims["iat"], timezone.utc),
                     snapshot=claims["snapshot"])
        db.add(row)
        db.flush()
    elif row.snapshot is None:
        raise HTTPException(410, "Recommendation deleted")
    result = as_record(row)
    db.commit()
    return result


@router.get("", response_model=list[SavedNutrition])
def history(user: Account, db: Database, limit: Annotated[int, Query(ge=1, le=100)] = 20,
            before_id: Annotated[int | None, Query(ge=1)] = None):
    query = select(Record).where(Record.user_id == user.id, Record.snapshot.is_not(None))
    if before_id is not None:
        query = query.where(Record.id < before_id)
    return [as_record(row) for row in db.scalars(query.order_by(Record.id.desc()).limit(limit))]


@router.get("/{record_id}", response_model=SavedNutrition)
def retrieve(record_id: int, user: Account, db: Database):
    return as_record(owned_record(db, user.id, record_id))


@router.put("/{record_id}/feedback", response_model=SavedNutrition)
def feedback(record_id: int, data: NutritionFeedback, user: Account, db: Database):
    lock_account(db, user.id)
    row = owned_record(db, user.id, record_id)
    if row.feedback is None:
        row.feedback = data.feedback
        row.feedback_at = datetime.now(timezone.utc)
    elif row.feedback != data.feedback:
        raise HTTPException(409, "Feedback already recorded")
    result = as_record(row)
    db.commit()
    return result


@router.delete("/{record_id}", status_code=204)
def remove(record_id: int, user: Account, db: Database):
    lock_account(db, user.id)
    owned_record(db, user.id, record_id)
    # Keep only retry metadata until this signed preview can no longer be saved.
    db.execute(update(Record).where(Record.id == record_id, Record.user_id == user.id)
               .values(snapshot=None, feedback=None, feedback_at=None))
    purge_expired_markers(db, user.id, int(datetime.now(timezone.utc).timestamp()))
    db.commit()
