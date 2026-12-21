from datetime import date
from typing import Annotated, Literal

from fastapi import APIRouter, Body, Depends, Header, HTTPException, Response
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user
from app.services.nutrition_history import (
    Completeness,
    assess_history,
    check_client_today,
    check_measurement_date,
    completeness,
    lock_account,
    meal_revision,
    meals_in_window,
)

router = APIRouter(tags=["nutrition history"])
Measurement = models.BodyweightMeasurement


def scoped_user(
    user: Annotated[models.User, Depends(get_current_user)],
    account_id: Annotated[int | None, Header(alias="X-IronCoach-Account")] = None,
) -> models.User:
    if account_id is not None and account_id != user.id:
        raise HTTPException(409, "Account changed")
    return user


Account = Annotated[models.User, Depends(scoped_user)]
Database = Annotated[Session, Depends(get_db)]


class BodyweightInput(BaseModel):
    date: schemas.WaterDate
    weight_kg: float = Field(strict=True, ge=25, le=350, allow_inf_nan=False)


class BodyweightOutput(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    date: date
    weight_kg: float


class BodyweightImportInput(BodyweightInput):
    source_id: str = Field(min_length=1, max_length=100)


class BodyweightImportOutput(BaseModel):
    acknowledged: list[str]


class NutritionConfirmationInput(BaseModel):
    status: Completeness
    today: schemas.WaterDate
    meal_revision: str = Field(pattern=r"^[a-f0-9]{64}$")


class NutritionConfirmationOutput(BaseModel):
    date: date
    status: Completeness
    meal_revision: str


class NutritionReadinessOutput(BaseModel):
    start_date: date
    end_date: date
    weight_days: int
    weight_span_days: int
    weight_days_by_week: list[int]
    complete_intake_days_by_week: list[int]
    complete_intake_days: int
    usable_intake_days: int
    usable_intake_days_by_week: list[int]
    incomplete_intake_days: int
    unknown_intake_days: int
    data_ready: bool
    rule_codes: list[Literal[
        "WEIGHT_COVERAGE_REQUIRED", "COMPLETE_INTAKE_COVERAGE_REQUIRED", "HISTORY_COVERAGE_MET"
    ]]
    rule_version: Literal["0.2.0"]


def owned_measurement(db: Session, user_id: int, measurement_id: int) -> Measurement:
    row = db.scalar(select(Measurement).where(
        Measurement.user_id == user_id, Measurement.id == measurement_id
    ))
    if row is None:
        raise HTTPException(404, "Bodyweight measurement not found")
    return row


def identical_measurement(db: Session, user_id: int, data: BodyweightInput) -> Measurement | None:
    return db.scalar(select(Measurement).where(
        Measurement.user_id == user_id, Measurement.date == data.date,
        Measurement.weight_kg == data.weight_kg,
    ))


def create_measurement(db: Session, user_id: int, data: BodyweightInput) -> Measurement:
    row = identical_measurement(db, user_id, data)
    if row is None:
        row = Measurement(user_id=user_id, date=data.date, weight_kg=data.weight_kg)
        db.add(row)
        db.flush()
    return row


@router.get("/bodyweights", response_model=list[BodyweightOutput])
def list_bodyweights(user: Account, db: Database, response: Response):
    response.headers["Cache-Control"] = "no-store"
    return list(db.scalars(
        select(Measurement).where(Measurement.user_id == user.id).order_by(Measurement.date, Measurement.id)
    ))


@router.post("/bodyweights", response_model=BodyweightOutput, status_code=201)
def add_bodyweight(data: BodyweightInput, user: Account, db: Database, response: Response):
    check_measurement_date(data.date)
    lock_account(db, user.id)
    result = BodyweightOutput.model_validate(create_measurement(db, user.id, data))
    db.commit()
    response.headers["Cache-Control"] = "no-store"
    return result


@router.post("/bodyweights/import", response_model=BodyweightImportOutput)
def import_bodyweights(
    entries: Annotated[list[BodyweightImportInput], Body(max_length=180)],
    user: Account,
    db: Database,
    response: Response,
):
    for entry in entries:
        check_measurement_date(entry.date)
    source_ids = [entry.source_id for entry in entries]
    if len(set(source_ids)) != len(source_ids):
        raise HTTPException(422, "Duplicate import source IDs")
    lock_account(db, user.id)
    for entry in entries:
        if db.get(models.BodyweightImport, (user.id, entry.source_id)) is None:
            create_measurement(db, user.id, entry)
            db.add(models.BodyweightImport(user_id=user.id, source_id=entry.source_id))
    db.commit()
    response.headers["Cache-Control"] = "no-store"
    return BodyweightImportOutput(acknowledged=source_ids)


@router.get("/bodyweights/{measurement_id}", response_model=BodyweightOutput)
def get_bodyweight(measurement_id: int, user: Account, db: Database, response: Response):
    response.headers["Cache-Control"] = "no-store"
    return owned_measurement(db, user.id, measurement_id)


@router.put("/bodyweights/{measurement_id}", response_model=BodyweightOutput)
def replace_bodyweight(
    measurement_id: int, data: BodyweightInput, user: Account, db: Database, response: Response
):
    check_measurement_date(data.date)
    lock_account(db, user.id)
    row = owned_measurement(db, user.id, measurement_id)
    duplicate = identical_measurement(db, user.id, data)
    if duplicate is not None and duplicate.id != row.id:
        raise HTTPException(409, "An identical measurement already exists")
    row.date, row.weight_kg = data.date, data.weight_kg
    result = BodyweightOutput.model_validate(row)
    db.commit()
    response.headers["Cache-Control"] = "no-store"
    return result


@router.delete("/bodyweights/{measurement_id}", status_code=204)
def delete_bodyweight(measurement_id: int, user: Account, db: Database):
    lock_account(db, user.id)
    db.delete(owned_measurement(db, user.id, measurement_id))
    db.commit()


@router.put("/nutrition/days/{day}/completeness", response_model=NutritionConfirmationOutput)
def set_completeness(
    day: schemas.WaterDate, data: NutritionConfirmationInput, user: Account, db: Database, response: Response,
):
    check_client_today(data.today)
    if day >= data.today and data.status == "complete":
        raise HTTPException(422, "Only a finished local calendar day can be complete")
    if day > data.today:
        raise HTTPException(422, "Cannot classify a future day")
    lock_account(db, user.id)
    meals = meals_in_window(db, user.id, day, day)
    revision = meal_revision(meals)
    if revision != data.meal_revision:
        raise HTTPException(409, "Meals changed. Refresh the day and confirm again.")
    if data.status == "complete" and not meals:
        raise HTTPException(422, "A day without logged meals cannot be complete")
    row = db.get(models.NutritionDayConfirmation, (user.id, day))
    if data.status == "unknown":
        if row is not None:
            db.delete(row)
    elif row is None:
        db.add(models.NutritionDayConfirmation(
            user_id=user.id, date=day, status=data.status, meal_revision=revision
        ))
    else:
        row.status, row.meal_revision = data.status, revision
    db.commit()
    response.headers["Cache-Control"] = "no-store"
    return NutritionConfirmationOutput(date=day, status=data.status, meal_revision=revision)


@router.get("/nutrition/readiness", response_model=NutritionReadinessOutput)
def nutrition_readiness(today: schemas.WaterDate, user: Account, db: Database, response: Response):
    check_client_today(today)
    response.headers["Cache-Control"] = "no-store"
    return assess_history(db, user.id, today)
