import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/custom_meal.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/local_custom_meal_repository.dart';
import '../../auth/application/auth_provider.dart';
import 'nutrition_providers.dart';

final customMealsProvider =
    NotifierProvider<CustomMealsNotifier, List<CustomMeal>>(
      CustomMealsNotifier.new,
    );

/// Reactive user-scoped CRUD & diary logging controller for saved [CustomMeal]
/// templates. Saved definitions stay strictly separated from daily [MealLog]
/// entries so editing/deleting a template never alters historical logs.
class CustomMealsNotifier extends Notifier<List<CustomMeal>> {
  String? _loadedScope;

  @override
  List<CustomMeal> build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    _loadedScope = email;
    if (email == null) {
      return const <CustomMeal>[];
    }

    final repo = ref.watch(localCustomMealRepositoryProvider);
    final sync = repo.loadSync(userScope: email);
    if (sync != null) {
      return sync;
    }

    Future<void>.microtask(() => _hydrate(email));
    return const <CustomMeal>[];
  }

  Future<void> _hydrate(String scope) async {
    final loaded = await ref
        .read(localCustomMealRepositoryProvider)
        .listMeals(userScope: scope);
    if (_loadedScope != scope) return;
    state = loaded;
  }

  Future<CustomMeal> createMeal({
    required String name,
    required double calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
  }) async {
    final now = DateTime.now().toUtc();
    final meal = CustomMeal(
      id: 'cm_${now.microsecondsSinceEpoch}',
      name: name.trim(),
      calories: double.parse(calories.toStringAsFixed(2)),
      proteinG: double.parse(proteinG.toStringAsFixed(2)),
      carbsG: double.parse(carbsG.toStringAsFixed(2)),
      fatG: double.parse(fatG.toStringAsFixed(2)),
      createdAt: now,
      updatedAt: now,
    );

    final repo = ref.read(localCustomMealRepositoryProvider);
    final scope = _loadedScope;
    await repo.saveMeal(meal, userScope: scope);
    if (_loadedScope == scope) {
      state = await repo.listMeals(userScope: scope);
    }
    return meal;
  }

  Future<CustomMeal> updateMeal(
    CustomMeal existing, {
    required String name,
    required double calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
  }) async {
    final trimmedName = name.trim();
    final roundedCal = double.parse(calories.toStringAsFixed(2));
    final roundedP = double.parse(proteinG.toStringAsFixed(2));
    final roundedC = double.parse(carbsG.toStringAsFixed(2));
    final roundedF = double.parse(fatG.toStringAsFixed(2));

    final definitionChanged =
        trimmedName != existing.name ||
        roundedCal != existing.calories ||
        roundedP != existing.proteinG ||
        roundedC != existing.carbsG ||
        roundedF != existing.fatG;

    final updated = existing.copyWith(
      name: trimmedName,
      calories: roundedCal,
      proteinG: roundedP,
      carbsG: roundedC,
      fatG: roundedF,
      updatedAt: DateTime.now().toUtc(),
      clearBackendFoodId: definitionChanged,
    );

    final repo = ref.read(localCustomMealRepositoryProvider);
    final scope = _loadedScope;
    await repo.saveMeal(updated, userScope: scope);
    if (_loadedScope == scope) {
      state = await repo.listMeals(userScope: scope);
    }
    return updated;
  }

  Future<void> deleteMeal(String mealId) async {
    final repo = ref.read(localCustomMealRepositoryProvider);
    final scope = _loadedScope;
    await repo.deleteMeal(mealId, userScope: scope);
    if (_loadedScope == scope) {
      state = await repo.listMeals(userScope: scope);
    }
  }

  /// Logs [meal] into the backend daily food diary (`POST /foods` snapshot if
  /// needed + `POST /meals`), then synchronizes Nutrition and Home providers.
  ///
  /// Does not alter [meal]'s name, macros, or `updatedAt`.
  Future<MealLog> logCustomMeal({
    required CustomMeal meal,
    required String dateIso,
    String? mealType,
    double servings = 1.0,
  }) async {
    if (ref.read(authProvider).isGuest) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sign in required to log meals.',
      );
    }

    final spec = meal.toBackendFoodSpec();
    final quantityG = double.parse(
      (spec.baseQuantityG * servings).clamp(0.1, 5000.0).toStringAsFixed(2),
    );
    final scope = _loadedScope;
    final foodRepo = ref.read(foodRepositoryProvider);
    final actions = ref.read(nutritionActionsProvider);
    final localRepo = ref.read(localCustomMealRepositoryProvider);

    var foodId = meal.backendFoodId;
    if (foodId == null) {
      final createdFood = await foodRepo.createFood(spec.food);
      foodId = createdFood.id;
      await _cacheBackendFoodId(
        localRepo: localRepo,
        meal: meal,
        foodId: foodId,
        scope: scope,
      );
    }

    try {
      return await actions.logMeal(
        MealCreate(
          foodId: foodId,
          quantityG: quantityG,
          date: dateIso,
          mealType: mealType,
        ),
      );
    } on ApiException catch (e) {
      // If cached food ID was not found on the server, recreate snapshot once.
      if (e.statusCode == 404 && meal.backendFoodId != null) {
        final recreatedFood = await foodRepo.createFood(spec.food);
        await _cacheBackendFoodId(
          localRepo: localRepo,
          meal: meal,
          foodId: recreatedFood.id,
          scope: scope,
        );
        return actions.logMeal(
          MealCreate(
            foodId: recreatedFood.id,
            quantityG: quantityG,
            date: dateIso,
            mealType: mealType,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _cacheBackendFoodId({
    required LocalCustomMealRepository localRepo,
    required CustomMeal meal,
    required int foodId,
    required String? scope,
  }) async {
    final latest = state.cast<CustomMeal?>().firstWhere(
      (m) => m?.id == meal.id,
      orElse: () => meal,
    );
    if (latest == null) return;
    final synced = latest.copyWith(backendFoodId: foodId);
    await localRepo.saveMeal(synced, userScope: scope);
    if (_loadedScope == scope) {
      state = [for (final item in state) item.id == synced.id ? synced : item];
    }
  }
}
