"""Deterministic initial maintenance estimate (NASEM 2023, Table 5-16)."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, StrictBool

EquationSex = Literal["female", "male"]
ActivityLevel = Literal["inactive", "low_active", "active", "very_active"]
RuleCode = Literal[
    "AGE_OUTSIDE_ADULT_EQUATION",
    "CONTRAINDICATION_REPORTED",
    "ELIGIBILITY_UNKNOWN",
    "INPUTS_REQUIRED",
    "LOW_BMI_REVIEW",
    "ESTIMATE_OUTSIDE_PREVIEW_RANGE",
    "NASEM_2023_ADULT_EER",
]

RULE_VERSION = "0.1.0"
# Intercept, age, height in cm, weight in kg.
COEFFICIENTS = {
    ("female", "inactive"): (584.90, -7.01, 5.72, 11.71),
    ("female", "low_active"): (575.77, -7.01, 6.60, 12.14),
    ("female", "active"): (710.25, -7.01, 6.54, 12.34),
    ("female", "very_active"): (511.83, -7.01, 9.07, 12.56),
    ("male", "inactive"): (753.07, -10.83, 6.50, 14.10),
    ("male", "low_active"): (581.47, -10.83, 8.30, 14.94),
    ("male", "active"): (1004.82, -10.83, 6.52, 15.91),
    ("male", "very_active"): (-517.88, -10.83, 15.61, 19.11),
}


class InitialNutritionRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    age: int | None = Field(default=None, strict=True, ge=0, le=120)
    height_cm: float | None = Field(default=None, strict=True, ge=100, le=250)
    weight_kg: float | None = Field(default=None, strict=True, ge=25, le=350)
    equation_sex: EquationSex | None = None
    activity_level: ActivityLevel | None = None
    pregnant_or_lactating: StrictBool | None = None
    eating_disorder_risk: StrictBool | None = None
    other_contraindication: StrictBool | None = None


class InitialNutritionResult(BaseModel):
    status: Literal["initial_estimate", "declined"]
    rule_code: RuleCode
    rule_version: Literal["0.1.0"] = RULE_VERSION
    estimated_maintenance_kcal_per_day: int | None = None
    model_rmse_kcal_per_day: int | None = None


def decline(code: RuleCode) -> InitialNutritionResult:
    return InitialNutritionResult(status="declined", rule_code=code)


def estimate_initial(
    data: InitialNutritionRequest, *, profile_age: int | None = None
) -> InitialNutritionResult:
    age, height, weight = data.age, data.height_cm, data.weight_kg
    if (age is not None and age < 19) or (profile_age is not None and profile_age < 19):
        return decline("AGE_OUTSIDE_ADULT_EQUATION")

    screening = (
        data.pregnant_or_lactating,
        data.eating_disorder_risk,
        data.other_contraindication,
    )
    if any(answer is True for answer in screening):
        return decline("CONTRAINDICATION_REPORTED")
    if age is None or any(answer is None for answer in screening):
        return decline("ELIGIBILITY_UNKNOWN")

    sex, activity = data.equation_sex, data.activity_level
    if height is None or weight is None or sex is None or activity is None:
        return decline("INPUTS_REQUIRED")
    if weight / (height / 100) ** 2 < 18.5:
        return decline("LOW_BMI_REVIEW")

    intercept, age_factor, height_factor, weight_factor = COEFFICIENTS[sex, activity]
    estimate = intercept + age_factor * age + height_factor * height + weight_factor * weight
    if not 1400 <= estimate <= 4500:
        return decline("ESTIMATE_OUTSIDE_PREVIEW_RANGE")

    return InitialNutritionResult(
        status="initial_estimate",
        rule_code="NASEM_2023_ADULT_EER",
        estimated_maintenance_kcal_per_day=round(estimate),
        model_rmse_kcal_per_day=246 if sex == "female" else 339,
    )
