from datetime import date, datetime, timezone

from sqlalchemy import JSON, Boolean, CheckConstraint, Date, DateTime, Float, ForeignKey, Index, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.services.catalog_ar import EXERCISES_AR


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    weight_kg: Mapped[float | None] = mapped_column(Float, nullable=True)
    height_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    age: Mapped[int | None] = mapped_column(Integer, nullable=True)
    goal: Mapped[str | None] = mapped_column(String(100), nullable=True)  # e.g. "build_muscle"
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)

    auth_version: Mapped[int] = mapped_column(server_default="0")
    display_name: Mapped[str | None] = mapped_column(String(100), nullable=True)

    water_goal_ml: Mapped[int] = mapped_column(server_default="2000")

    sessions: Mapped[list["WorkoutSession"]] = relationship(back_populates="user")


class WaterEntry(Base):
    __tablename__ = "water_entries"
    __table_args__ = (
        CheckConstraint("amount_ml BETWEEN 1 AND 5000"),
        Index("ix_water_entries_user_date", "user_id", "date", "id"),
        {"sqlite_autoincrement": True},
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    date: Mapped[date] = mapped_column(Date)
    amount_ml: Mapped[int]


class ChatConversation(Base):
    __tablename__ = "chat_conversations"
    __table_args__ = (
        Index("ix_chat_conversations_user_activity", "user_id", "updated_at", "id"),
        {"sqlite_autoincrement": True},
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    recommendation_id: Mapped[int | None] = mapped_column(ForeignKey("training_recommendations.id"))
    title: Mapped[str] = mapped_column(String(100))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class ChatMessage(Base):
    __tablename__ = "chat_messages"
    __table_args__ = (
        Index("ix_chat_messages_conversation_id_id", "conversation_id", "id"),
        {"sqlite_autoincrement": True},
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("chat_conversations.id", ondelete="CASCADE"))
    role: Mapped[str] = mapped_column(String(9))
    content: Mapped[str] = mapped_column(Text)
    is_mock: Mapped[bool | None]
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class DailyRecommendation(Base):
    __tablename__ = "daily_recommendations"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), primary_key=True)
    date: Mapped[date] = mapped_column(Date, primary_key=True)
    kind: Mapped[str] = mapped_column(String(24))


class PasswordResetCode(Base):
    __tablename__ = "password_reset_codes"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    digest: Mapped[str] = mapped_column(String(64))
    expires_at: Mapped[int]
    attempts: Mapped[int]


class PasswordResetLimit(Base):
    __tablename__ = "password_reset_limits"

    key: Mapped[str] = mapped_column(String(64), primary_key=True)
    expires_at: Mapped[int] = mapped_column(index=True)
    count: Mapped[int]


class Exercise(Base):
    """Imported from free-exercise-db (public domain). See app/services/exercise_import.py."""

    __tablename__ = "exercises"

    id: Mapped[int] = mapped_column(primary_key=True)
    source_id: Mapped[str | None] = mapped_column(String(150), unique=True, index=True, nullable=True)
    name: Mapped[str] = mapped_column(String(150), index=True)
    muscle_group: Mapped[str] = mapped_column(String(50), index=True)  # = first primary muscle
    equipment: Mapped[str | None] = mapped_column(String(50), nullable=True)
    level: Mapped[str | None] = mapped_column(String(30), nullable=True)
    category: Mapped[str | None] = mapped_column(String(50), nullable=True)
    primary_muscles: Mapped[list] = mapped_column(JSON, default=list)
    secondary_muscles: Mapped[list] = mapped_column(JSON, default=list)
    instructions: Mapped[list] = mapped_column(JSON, default=list)
    images: Mapped[list] = mapped_column(JSON, default=list)  # relative paths

    @property
    def name_ar(self) -> str | None:
        return EXERCISES_AR.get(self.source_id, {}).get("name")

    @property
    def instructions_ar(self) -> list[str] | None:
        steps = EXERCISES_AR.get(self.source_id, {}).get("instructions")
        return steps if steps and len(steps) == len(self.instructions) else None


class WorkoutSession(Base):
    __tablename__ = "workout_sessions"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    date: Mapped[date] = mapped_column(Date, default=date.today)
    notes: Mapped[str | None] = mapped_column(String(500), nullable=True)

    user: Mapped[User] = relationship(back_populates="sessions")
    sets: Mapped[list["WorkoutSet"]] = relationship(
        back_populates="session", cascade="all, delete-orphan"
    )


class WorkoutSet(Base):
    __tablename__ = "workout_sets"

    id: Mapped[int] = mapped_column(primary_key=True)
    session_id: Mapped[int] = mapped_column(ForeignKey("workout_sessions.id"), index=True)
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id"), index=True)
    weight_kg: Mapped[float] = mapped_column(Float)
    reps: Mapped[int] = mapped_column(Integer)
    estimated_1rm_kg: Mapped[float] = mapped_column(Float)
    is_pr: Mapped[bool] = mapped_column(Boolean, default=False)
    rir: Mapped[int | None] = mapped_column(Integer, nullable=True)
    set_type: Mapped[str | None] = mapped_column(String(20), nullable=True)
    technique_ok: Mapped[bool | None] = mapped_column(Boolean, nullable=True)
    pain_reported: Mapped[bool | None] = mapped_column(Boolean, nullable=True)

    session: Mapped[WorkoutSession] = relationship(back_populates="sets")
    exercise: Mapped[Exercise] = relationship()


class Food(Base):
    """Nutrition values per 100 g.

    source: usda_foundation | usda_sr_legacy | custom (team-written seed) | user (created in the app)
    owner_user_id is set only for foods a user created; those are visible only to that user.
    """

    __tablename__ = "foods"

    id: Mapped[int] = mapped_column(primary_key=True)
    source: Mapped[str] = mapped_column(String(30), default="custom")
    source_id: Mapped[str | None] = mapped_column(String(100), unique=True, index=True, nullable=True)
    owner_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True, nullable=True)
    name: Mapped[str] = mapped_column(String(250), index=True)
    name_ar: Mapped[str | None] = mapped_column(String(250), nullable=True)
    calories: Mapped[float] = mapped_column(Float)
    protein_g: Mapped[float] = mapped_column(Float)
    carbs_g: Mapped[float] = mapped_column(Float)
    fat_g: Mapped[float] = mapped_column(Float)


class MealLog(Base):
    __tablename__ = "meal_logs"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    food_id: Mapped[int] = mapped_column(ForeignKey("foods.id"))
    quantity_g: Mapped[float] = mapped_column(Float)
    date: Mapped[date] = mapped_column(Date, default=date.today)
    meal_type: Mapped[str | None] = mapped_column(String(20), nullable=True)

    food: Mapped[Food] = relationship()



class NutritionRecommendation(Base):
    __tablename__ = "nutrition_recommendations"
    __table_args__ = (
        Index("ix_nutrition_recommendations_user_id", "user_id", "id"),
        UniqueConstraint("user_id", "receipt_id"),
        CheckConstraint("feedback IN ('accepted', 'rejected')"),
        {"sqlite_autoincrement": True},
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    receipt_id: Mapped[str] = mapped_column(String(32))
    expires_at: Mapped[int]
    previewed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    snapshot: Mapped[dict | None] = mapped_column(JSON(none_as_null=True))
    feedback: Mapped[str | None] = mapped_column(String(10))
    feedback_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TrainingRecommendation(Base):
    """Immutable decision snapshot; feedback never changes a workout."""

    __tablename__ = "training_recommendations"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    exercise_id: Mapped[int] = mapped_column(ForeignKey("exercises.id"))
    request_data: Mapped[dict] = mapped_column(JSON)
    decision_data: Mapped[dict] = mapped_column(JSON)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    feedback: Mapped[str | None] = mapped_column(String(20), nullable=True)
    feedback_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class BodyweightMeasurement(Base):
    __tablename__ = "bodyweight_measurements"
    __table_args__ = (
        CheckConstraint("weight_kg > 0 AND weight_kg <= 500"),
        UniqueConstraint("user_id", "date", "weight_kg"),
        {"sqlite_autoincrement": True},
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    date: Mapped[date] = mapped_column(Date)
    weight_kg: Mapped[float] = mapped_column(Float)


class BodyweightImport(Base):
    __tablename__ = "bodyweight_imports"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), primary_key=True)
    source_id: Mapped[str] = mapped_column(String(100), primary_key=True)


class NutritionDayConfirmation(Base):
    __tablename__ = "nutrition_day_confirmations"
    __table_args__ = (CheckConstraint("status IN ('complete', 'incomplete')"),)

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), primary_key=True)
    date: Mapped[date] = mapped_column(Date, primary_key=True)
    status: Mapped[str] = mapped_column(String(10))
    meal_revision: Mapped[str] = mapped_column(String(64))
