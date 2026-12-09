# Meal logging activity verification

The diagram covers the two Flutter entry paths that reach `POST /meals`. The catalog path supplies a selected food and grams. The saved custom meal path supplies a template and servings, which Flutter converts into a food ID and grams.

| Step | Evidence in the repository |
|---|---|
| Pick a catalog food or use a preselected food | [Meal form and preselection](../../../../mobile/lib/features/nutrition/presentation/log_meal_screen.dart#L58) · [Food picker](../../../../mobile/lib/features/nutrition/presentation/foods_browser_sheet.dart#L42) · [Visible foods query](../../../../backend/app/routers/foods.py#L22) |
| Validate quantity and set date and meal type | [Log meal submission](../../../../mobile/lib/features/nutrition/presentation/log_meal_screen.dart#L134) · [Meal request schema](../../../../backend/app/schemas.py#L231) |
| Convert custom meal servings and resolve a private food ID | [Saved template form](../../../../mobile/lib/features/nutrition/presentation/custom_meals_widgets.dart#L893) · [Custom meal provider](../../../../mobile/lib/features/nutrition/application/custom_meals_providers.dart#L129) · [Private food creation](../../../../backend/app/routers/foods.py#L94) |
| Verify account, food access and save the entry | [Create meal endpoint](../../../../backend/app/routers/meals.py#L29) |
| Calculate portion nutrients and return daily totals | [Scaling by grams](../../../../backend/app/services/nutrition.py#L10) · [Daily totals endpoint](../../../../backend/app/routers/meals.py#L53) |
| Refresh diary data | [Provider invalidation after save](../../../../mobile/lib/features/nutrition/application/nutrition_providers.dart#L122) · [Current date diary UI](../../../../mobile/lib/features/nutrition/presentation/nutrition_screen.dart#L162) |

The regular meal form requires a food and a quantity greater than zero and at most 5,000 g. A saved custom meal can reuse a cached private food ID. If an ID is absent, Flutter creates a private food from the template through `POST /foods`. If a cached ID produces a 404, Flutter creates a replacement once and retries the diary submission. [Form validation](../../../../mobile/lib/features/nutrition/presentation/log_meal_screen.dart#L134) · [Custom meal retry](../../../../mobile/lib/features/nutrition/application/custom_meals_providers.dart#L149)

The portion calculation uses the food's per-100 g nutrients times `quantity_g / 100` and rounds each value to one decimal place. The daily endpoint sums the calculated portions. The save transaction also removes a previous complete-day confirmation for the affected date so nutrition readiness reflects the updated log. [Nutrition calculations](../../../../backend/app/services/nutrition.py#L10) · [Meal save and invalidation](../../../../backend/app/routers/meals.py#L41)

The two rendered files were inspected visually. Draw.io and SVG were compared for matching labels and routes. The shared focused backend run for the workout and meal diagrams passed 19 tests in memory. It retained one existing TestClient deprecation warning. [API regression tests](../../../../backend/tests/test_api.py) · [Meal-history tests](../../../../backend/tests/test_nutrition_history.py)
