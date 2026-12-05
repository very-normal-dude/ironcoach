import pytest

from app.services.intelligence.nutrition_engine import InitialNutritionRequest, estimate_initial


BASE = {
    "age": 30,
    "height_cm": 170,
    "weight_kg": 70,
    "equation_sex": "female",
    "activity_level": "inactive",
    "pregnant_or_lactating": False,
    "eating_disorder_risk": False,
    "other_contraindication": False,
}


@pytest.mark.parametrize(("sex", "activity", "expected"), [
    ("female", "inactive", 2167),
    ("female", "low_active", 2337),
    ("female", "active", 2476),
    ("female", "very_active", 2723),
    ("male", "inactive", 2520),
    ("male", "low_active", 2713),
    ("male", "active", 2902),
    ("male", "very_active", 3149),
])
def test_nasem_equation(sex, activity, expected):
    request = InitialNutritionRequest(**(BASE | {"equation_sex": sex, "activity_level": activity}))
    result = estimate_initial(request)
    assert result.status == "initial_estimate"
    assert result.rule_code == "NASEM_2023_ADULT_EER"
    assert result.estimated_maintenance_kcal_per_day == expected
    assert result.model_rmse_kcal_per_day == (246 if sex == "female" else 339)


@pytest.mark.parametrize(("changed", "code"), [
    ({"age": 17}, "AGE_OUTSIDE_ADULT_EQUATION"),
    ({"age": 18}, "AGE_OUTSIDE_ADULT_EQUATION"),
    ({"age": None}, "ELIGIBILITY_UNKNOWN"),
    ({"pregnant_or_lactating": None}, "ELIGIBILITY_UNKNOWN"),
    ({"eating_disorder_risk": None}, "ELIGIBILITY_UNKNOWN"),
    ({"other_contraindication": None}, "ELIGIBILITY_UNKNOWN"),
    ({"pregnant_or_lactating": True}, "CONTRAINDICATION_REPORTED"),
    ({"eating_disorder_risk": True}, "CONTRAINDICATION_REPORTED"),
    ({"other_contraindication": True}, "CONTRAINDICATION_REPORTED"),
    ({"equation_sex": None}, "INPUTS_REQUIRED"),
    ({"activity_level": None}, "INPUTS_REQUIRED"),
    ({"height_cm": None}, "INPUTS_REQUIRED"),
    ({"weight_kg": None}, "INPUTS_REQUIRED"),
    ({"weight_kg": 45}, "LOW_BMI_REVIEW"),
    ({"age": 90, "height_cm": 140, "weight_kg": 40}, "ESTIMATE_OUTSIDE_PREVIEW_RANGE"),
    ({"weight_kg": 350}, "ESTIMATE_OUTSIDE_PREVIEW_RANGE"),
])
def test_decline_has_no_estimate(changed, code):
    result = estimate_initial(InitialNutritionRequest(**(BASE | changed)))
    assert result.status == "declined"
    assert result.rule_code == code
    assert result.estimated_maintenance_kcal_per_day is None
    assert result.model_rmse_kcal_per_day is None


def test_youngest_supported_age():
    result = estimate_initial(InitialNutritionRequest(**(BASE | {"age": 19})))
    assert result.status == "initial_estimate"
