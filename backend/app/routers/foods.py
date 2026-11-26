from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user

router = APIRouter(tags=["foods"])


def visible_to(user: models.User):
    """Shared foods (no owner) plus the foods this user created."""
    return or_(models.Food.owner_user_id.is_(None), models.Food.owner_user_id == user.id)


@router.get("/foods", response_model=list[schemas.FoodOut])
def list_foods(
    q: str | None = Query(default=None, max_length=100, description="words to find (English or Arabic)"),
    mine: bool = Query(default=False, description="only foods you created"),
    limit: int = Query(default=30, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Search foods. Every word must appear in the English or Arabic name, in any order,
    so 'chicken breast' finds 'Chicken, broilers or fryers, breast, cooked'."""
    stmt = select(models.Food).where(visible_to(user))
    if mine:
        stmt = stmt.where(models.Food.owner_user_id == user.id)
    for word in (q or "").split()[:6]:
        like = f"%{word}%"
        stmt = stmt.where(or_(models.Food.name.ilike(like), models.Food.name_ar.ilike(like)))
    # shorter names first: they tend to be the plain, generic version of a food
    stmt = stmt.order_by(func.length(models.Food.name), models.Food.name).limit(limit).offset(offset)
    return db.scalars(stmt).all()


@router.get("/foods/{food_id}", response_model=schemas.FoodOut)
def get_food(
    food_id: int,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    food = db.scalar(select(models.Food).where(models.Food.id == food_id, visible_to(user)))
    if food is None:
        raise HTTPException(status_code=404, detail="Food not found")
    return food


@router.post("/foods", response_model=schemas.FoodOut, status_code=201)
def create_food(
    data: schemas.FoodCreate,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Add your own food (for example a local dish). Only you can see and log it."""
    food = models.Food(source="user", owner_user_id=user.id, **data.model_dump())
    db.add(food)
    db.commit()
    db.refresh(food)
    return food
