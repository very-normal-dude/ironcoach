import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/metric_limits.dart';
import 'package:iron_coach/data/models/custom_meal.dart';

void main() {
  test('metric boundaries and invalid numbers', () {
    for (final n in [25.0, 350.0]) {
      expect(MetricLimits.bodyWeight(n), isTrue);
    }
    for (final n in [24.99, 350.01, double.nan, double.infinity]) {
      expect(MetricLimits.bodyWeight(n), isFalse);
    }
    expect(MetricLimits.height(100), isTrue);
    expect(MetricLimits.height(250), isTrue);
    expect(MetricLimits.height(99), isFalse);
    expect(MetricLimits.height(251), isFalse);
    expect(MetricLimits.load(0), isFalse);
    expect(MetricLimits.load(1000), isTrue);
    expect(MetricLimits.load(1001), isFalse);
    expect(MetricLimits.load(double.nan), isFalse);
    expect(MetricLimits.consistentEnergy(0, 0, 0, 100), isFalse);
    expect(MetricLimits.consistentEnergy(660, 40, 80, 20), isTrue);
  });

  test('custom serving preserves energy and fits 100g', () {
    final now = DateTime.now();
    final spec = CustomMeal(
      id: '1',
      name: 'Meal',
      calories: 660,
      proteinG: 40,
      carbsG: 80,
      fatG: 20,
      createdAt: now,
      updatedAt: now,
    ).toBackendFoodSpec();
    final food = spec.food;
    expect(food.proteinG + food.carbsG + food.fatG, lessThanOrEqualTo(100.5));
    expect(food.calories * spec.baseQuantityG / 100, closeTo(660, 0.001));
  });
}
