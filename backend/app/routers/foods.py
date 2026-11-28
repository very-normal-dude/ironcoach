from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import case, func, or_, select
from sqlalchemy.orm import Session

from app import models, schemas
from app.database import get_db
from app.deps import get_current_user

router = APIRouter(tags=["foods"])


def visible_to(user: models.User):
    """Shared foods (no owner) plus the foods this user created."""
    return or_(models.Food.owner_user_id.is_(None), models.Food.owner_user_id == user.id)


# USDA writes the state of a whole food as a comma-separated part: "Chicken, ground, raw".
# Processed or odd entries ("Chicken spread", "Gravy, chicken, dry") usually have none.
STATE_WORDS = ("raw", "cooked", "roasted", "boiled", "grilled", "baked", "fried", "steamed", "broiled", "stewed")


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
    so 'chicken breast' finds 'Chicken, broilers or fryers, breast, cooked'.

    Results are ordered by, in this order:
    1. foods YOU log most often (so your usual foods come first; with no search text this is
       your frequent-foods list),
    2. names that start with the first search word ('Chicken, ...' before 'Gravy, chicken'),
    3. source: your own and team-written foods, then USDA Foundation, then USDA SR Legacy,
    4. whole foods with a state such as raw or cooked, before processed items,
    5. shorter names, then alphabetical.
    """
    words = [w for w in (word.replace("%", "").replace("_", "") for word in (q or "").split()[:6]) if w]

    usage = (
        select(models.MealLog.food_id.label("food_id"), func.count(models.MealLog.id).label("times"))
        .where(models.MealLog.user_id == user.id)
        .group_by(models.MealLog.food_id)
        .subquery()
    )
    stmt = (
        select(models.Food)
        .outerjoin(usage, usage.c.food_id == models.Food.id)
        .where(visible_to(user))
    )
    if mine:
        stmt = stmt.where(models.Food.owner_user_id == user.id)
    for word in words:
        like = f"%{word}%"
        stmt = stmt.where(or_(models.Food.name.ilike(like), models.Food.name_ar.ilike(like)))

    order = [func.coalesce(usage.c.times, 0).desc()]
    if words:
        starts = f"{words[0]}%"
        order.append(
            case((or_(models.Food.name.ilike(starts), models.Food.name_ar.ilike(starts)), 0), else_=1)
        )
    order.append(
        case(
            (models.Food.source.in_(("user", "custom")), 0),
            (models.Food.source == "usda_foundation", 1),
            else_=2,
        )
    )
    state_patterns = [models.Food.name.ilike(f"%, {w}") for w in STATE_WORDS]
    state_patterns += [models.Food.name.ilike(f"%, {w},%") for w in STATE_WORDS]
    order.append(case((or_(*state_patterns), 0), else_=1))
    order += [func.length(models.Food.name), models.Food.name]

    return db.scalars(stmt.order_by(*order).limit(limit).offset(offset)).all()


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
