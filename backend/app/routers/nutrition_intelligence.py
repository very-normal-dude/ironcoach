from fastapi import APIRouter, Depends, Response

from app import models
from app.deps import get_current_user
from app.services.intelligence.nutrition_engine import (
    InitialNutritionRequest,
    InitialNutritionResult,
    estimate_initial,
)

router = APIRouter(prefix="/intelligence/nutrition", tags=["intelligence"])


@router.post("/initial-estimate", response_model=InitialNutritionResult)
def initial_nutrition_estimate(
    data: InitialNutritionRequest,
    response: Response,
    user: models.User = Depends(get_current_user),
) -> InitialNutritionResult:
    """Preview an adult maintenance estimate from explicitly supplied inputs."""
    response.headers["Cache-Control"] = "no-store"
    return estimate_initial(data, profile_age=user.age)
