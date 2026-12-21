from datetime import date as date_type
from datetime import datetime, timezone
from unicodedata import category

from typing import Annotated, Literal

from pydantic import AfterValidator, BeforeValidator, BaseModel, ConfigDict, EmailStr, Field, SecretStr, StrictBool, StringConstraints, computed_field, field_validator, model_validator

from app.config import settings


def image_url(relative_path: str) -> str:
    return f"{settings.exercise_image_base_url.rstrip('/')}/{relative_path}"


# ---------- Auth / users ----------
def normalize_display_name(value: object) -> object:
    if isinstance(value, str):
        return value.strip() or None
    return value


DisplayName = Annotated[str | None, Field(max_length=100), BeforeValidator(normalize_display_name)]


class UserCreate(BaseModel):
    age: int = Field(strict=True, ge=18, le=100)
    accepted_terms: bool = Field(strict=True, description="Privacy policy and terms accepted")

    @field_validator("accepted_terms")
    @classmethod
    def require_acceptance(cls, value: bool) -> bool:
        if not value:
            raise ValueError("Accept the privacy policy and terms to register")
        return value

    email: EmailStr
    password: str = Field(min_length=8, max_length=64)
    display_name: DisplayName = None


class PasswordChange(BaseModel):
    current_password: SecretStr
    new_password: SecretStr = Field(min_length=8, max_length=64)


class PasswordResetRequest(BaseModel):
    email: EmailStr


class PasswordResetConfirm(PasswordResetRequest):
    code: SecretStr = Field(json_schema_extra={"pattern": "^[0-9]{6}$"})
    new_password: SecretStr = Field(
        json_schema_extra={"minLength": 8, "maxLength": 64},
        description="8 to 64 characters and at most 72 UTF-8 bytes.",
    )


class PasswordResetAccepted(BaseModel):
    message: str


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: EmailStr
    display_name: DisplayName = None
    weight_kg: float | None = None
    height_cm: float | None = None
    age: int | None = None
    goal: str | None = None


class UserProfileUpdate(BaseModel):
    display_name: DisplayName = None
    weight_kg: float | None = Field(default=None, strict=True, ge=25, le=350)
    height_cm: float | None = Field(default=None, strict=True, ge=100, le=250)
    age: int | None = Field(default=None, strict=True, ge=18, le=100)
    goal: str | None = Field(default=None, max_length=100)


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"


# ---------- Exercises ----------
class ExerciseOut(BaseModel):
    """Short version, used in lists."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    name_ar: str | None = None
    muscle_group: str
    equipment: str | None = None
    level: str | None = None
    category: str | None = None
    images: list[str] = Field(default_factory=list, exclude=True)  # internal; not sent

    @computed_field
    @property
    def thumbnail_url(self) -> str | None:
        return image_url(self.images[0]) if self.images else None


class ExerciseDetail(ExerciseOut):
    """Full version, used for one exercise."""

    source_id: str | None = None
    primary_muscles: list[str] = Field(default_factory=list)
    secondary_muscles: list[str] = Field(default_factory=list)
    instructions: list[str] = Field(default_factory=list)
    instructions_ar: list[str] | None = None

    @computed_field
    @property
    def image_urls(self) -> list[str]:
        return [image_url(path) for path in self.images]


# ---------- Workouts ----------
def logged_day(day: date_type) -> date_type:
    if day > date_type.today():
        raise ValueError("Cannot log a future date")
    return day


LoggedDay = Annotated[date_type, AfterValidator(logged_day)]


class SetCreate(BaseModel):
    exercise_id: int = Field(strict=True, gt=0)
    weight_kg: float = Field(strict=True, gt=0, le=1000)
    reps: int = Field(strict=True, ge=1, le=30)
    rir: int | None = Field(default=None, strict=True, ge=0, le=10)
    set_type: Literal["working", "warmup"] | None = None
    technique_ok: bool | None = None
    pain_reported: bool | None = None


class WorkoutCreate(BaseModel):
    date: LoggedDay | None = None  # defaults to today
    notes: str | None = Field(default=None, max_length=500)
    sets: list[SetCreate] = Field(min_length=1)


class SetOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    exercise_id: int
    weight_kg: float
    reps: int
    estimated_1rm_kg: float
    is_pr: bool = False
    rir: int | None = Field(default=None, strict=True, ge=0, le=10)
    set_type: Literal["working", "warmup"] | None = None
    technique_ok: bool | None = None
    pain_reported: bool | None = None


class WorkoutOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    date: date_type
    notes: str | None
    sets: list[SetOut]


class OneRMPoint(BaseModel):
    date: date_type
    best_estimated_1rm_kg: float


class OneRMResult(BaseModel):
    weight_kg: float
    reps: int
    formula: str
    estimated_1rm_kg: float


class LastSessionSet(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    weight_kg: float
    reps: int


class LastSessionOut(BaseModel):
    date: date_type | None  # null when the user has never done this exercise
    sets: list[LastSessionSet]


# ---------- Stats ----------
class ActivityDay(BaseModel):
    date: date_type
    workouts: int
    sets: int
    volume_kg: float  # sum of weight_kg * reps


class MuscleVolume(BaseModel):
    muscle_group: str
    sets: int
    volume_kg: float


# ---------- Foods and meals ----------
MealType = Literal["breakfast", "lunch", "dinner", "snack"]


class FoodOut(BaseModel):
    """Nutrition values are per 100 g."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    name_ar: str | None = None
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float
    source: str


class FoodCreate(BaseModel):
    """A food the user adds themselves. Values are per 100 g."""

    name: str = Field(min_length=1, max_length=250)
    name_ar: str | None = Field(default=None, max_length=250)
    calories: float = Field(strict=True, ge=0, le=900)
    protein_g: float = Field(strict=True, ge=0, le=100)
    carbs_g: float = Field(strict=True, ge=0, le=100)
    fat_g: float = Field(strict=True, ge=0, le=100)

    @model_validator(mode="after")
    def macros_fit_in_100g(self):
        if self.protein_g + self.carbs_g + self.fat_g > 100.5:
            raise ValueError("protein_g + carbs_g + fat_g cannot exceed 100 per 100 g")
        expected = 4 * (self.protein_g + self.carbs_g) + 9 * self.fat_g
        # Allow rounding and variations in label energy (e.g. fibre).
        if abs(self.calories - expected) > max(10, expected * 0.25) or (
            self.calories == 0 and expected > 0
        ):
            raise ValueError("Calories do not match the supplied macronutrients")
        return self


class Macros(BaseModel):
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float


class MealCreate(BaseModel):
    food_id: int = Field(strict=True, gt=0)
    quantity_g: float = Field(strict=True, gt=0, le=5000)
    date: LoggedDay | None = None  # defaults to today
    meal_type: MealType | None = None


class WaterGoal(BaseModel):
    goal_ml: int = Field(strict=True, ge=250, le=10000)


def parse_water_date(value: object) -> date_type:
    if isinstance(value, str):
        day = date_type.fromisoformat(value)
        if day.isoformat() == value:
            return day
    raise ValueError("Use a local calendar date in YYYY-MM-DD format")


WaterDate = Annotated[date_type, BeforeValidator(parse_water_date)]


class WaterCreate(BaseModel):
    date: Annotated[WaterDate, AfterValidator(logged_day)]
    amount_ml: int = Field(default=250, strict=True, ge=1, le=5000)


class WaterEntryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    date: date_type
    amount_ml: int


class WaterDay(WaterGoal):
    date: date_type
    total_ml: int
    entries: list[WaterEntryOut]


class MealLogOut(BaseModel):
    id: int
    date: date_type
    meal_type: MealType | None
    quantity_g: float
    food: FoodOut
    nutrition: Macros  # for the amount eaten (not per 100 g)


class DayMealsOut(BaseModel):
    date: date_type
    totals: Macros
    entries: list[MealLogOut]
    completeness: Literal["complete", "incomplete", "unknown"] = "unknown"
    meal_revision: str | None = None


class NutritionDay(BaseModel):
    date: date_type
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float
    meals: int


# ---------- AI coach ----------
ChatText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]


class AdviceOut(BaseModel):
    summary: dict  # the data summary the AI was given (no email or name)
    advice: str
    is_mock: bool  # true = demo text because no AI provider is configured


class ChatTurn(BaseModel):
    role: Literal["user", "assistant"]
    content: ChatText


class ChatRequest(BaseModel):
    message: ChatText
    share_personal_context: StrictBool = False
    experience_level: Literal["beginner", "intermediate", "advanced"] | None = None
    nutrition_receipt: str | None = Field(default=None, min_length=1, max_length=8192)
    recommendation_id: int | None = Field(default=None, gt=0)
    history: list[ChatTurn] = Field(default_factory=list, max_length=20)  # earlier turns; the last 10 are used
    save: bool = Field(default=False, description="Start a saved conversation when conversation_id is omitted.")
    conversation_id: int | None = Field(default=None, gt=0, description="Continue an owned saved conversation. Uses stored history.")


class ChatOut(BaseModel):
    reply: str
    is_mock: bool
    conversation_id: int | None = None


class ChatRename(BaseModel):
    model_config = ConfigDict(json_schema_extra={"examples": [{"title": "تمارين الأسبوع"}]})

    title: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]

    @field_validator("title")
    @classmethod
    def single_line(cls, value: str) -> str:
        if any(category(char) == "Cc" or char in "\u2028\u2029" for char in value):
            raise ValueError("Title must be a single line without control characters")
        return value


def _as_utc(value: datetime) -> datetime:
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


UtcDateTime = Annotated[datetime, AfterValidator(_as_utc)]


class ChatConversationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    recommendation_id: int | None
    created_at: UtcDateTime
    updated_at: UtcDateTime


class ChatMessageOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    role: Literal["user", "assistant"]
    content: str
    is_mock: bool | None
    created_at: UtcDateTime


class ChatConversationPage(BaseModel):
    items: list[ChatConversationOut]
    next_offset: int | None


class ChatConversationDetail(ChatConversationOut):
    messages: list[ChatMessageOut]
    next_before_id: int | None


DailyRecommendationKind = Literal["get_started", "log_workout", "log_meal", "review_day"]


class DailyRecommendationOut(BaseModel):
    date: date_type
    timezone: Literal["UTC"] = "UTC"
    source: Literal["rules"] = "rules"
    kind: DailyRecommendationKind
    title: str
    recommendation: str
