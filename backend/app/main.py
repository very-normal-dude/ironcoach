from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import select

from app import models
from app.database import SessionLocal, engine
from app.routers import intelligence, nutrition_history, nutrition_intelligence, nutrition_recommendations
from app.routers import advice, auth, chat, foods, meals, stats, water, workouts
from app.services.exercise_import import import_exercises
from app.migrations import initialize_database
from app.services.food_import import import_foods


def seed_exercises() -> None:
    """On first run (empty table) load the bundled exercise library."""
    with SessionLocal() as db:
        if db.scalar(select(models.Exercise.id).limit(1)) is None:
            import_exercises(db)


def seed_foods() -> None:
    """On first run (empty table) load foods_seed.json (USDA) and custom_foods.csv, if present.
    After building a new seed later, run: python scripts/import_foods.py"""
    with SessionLocal() as db:
        if db.scalar(select(models.Food.id).limit(1)) is None:
            import_foods(db)


@asynccontextmanager
async def lifespan(app: FastAPI):
    initialize_database(engine)
    seed_exercises()
    seed_foods()
    yield


app = FastAPI(title="IronCoach API", version="0.4.0", lifespan=lifespan)

# Open CORS for development so the Flutter web/emulator can call the API.
# Tighten this before any real deployment.
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"],
    expose_headers=["X-IronCoach-Nutrition-Preview"]
)

app.include_router(auth.router)
app.include_router(workouts.router)
app.include_router(foods.router)
app.include_router(meals.router)
app.include_router(water.router)
app.include_router(stats.router)
app.include_router(advice.router)
app.include_router(chat.router)
app.include_router(intelligence.router)
app.include_router(nutrition_intelligence.router)
app.include_router(nutrition_recommendations.router)
app.include_router(nutrition_history.router)


@app.get("/health", tags=["meta"])
def health():
    return {"status": "ok"}
