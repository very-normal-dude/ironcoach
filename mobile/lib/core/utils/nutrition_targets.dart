import '../../data/models/user.dart';

/// Calculated daily calorie and macronutrient targets derived from the user's
/// body metrics and active fitness goal.
class DailyNutritionTargets {
  const DailyNutritionTargets({
    required this.bmr,
    required this.maintenanceCalories,
    required this.calorieTarget,
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatTargetG,
    required this.weightKg,
    required this.goal,
  });

  final int bmr;
  final int maintenanceCalories;
  final int calorieTarget;
  final int proteinTargetG;
  final int carbsTargetG;
  final int fatTargetG;
  final double weightKg;
  final String? goal;
}

/// Shared Mifflin-St Jeor calorie and macro target calculator used across
/// Home Dashboard and Progress Body calculators so values never drift.
abstract final class NutritionTargetsCalculator {
  static const double defaultActivityMultiplier = 1.55;

  /// Returns `null` if body metrics (`weightKg`, `heightCm`, `age`) are
  /// incomplete or non-positive.
  static DailyNutritionTargets? calculate({
    required User? user,
    double? latestBodyWeightKg,
    double activityMultiplier = defaultActivityMultiplier,
  }) {
    final weight = latestBodyWeightKg ?? user?.weightKg;
    final heightCm = user?.heightCm;
    final age = user?.age;

    if (weight == null ||
        heightCm == null ||
        age == null ||
        weight <= 0 ||
        heightCm <= 0 ||
        age <= 0 ||
        !weight.isFinite ||
        !heightCm.isFinite) {
      return null;
    }

    final normalizedGoal = user?.goal?.trim().toLowerCase();
    final bmr = (10 * weight + 6.25 * heightCm - 5 * age).round();
    final maintenance = (bmr * activityMultiplier).round();
    final goalOffset = switch (normalizedGoal) {
      'build_muscle' => 250,
      'gain_strength' || 'strength' => 200,
      'lose_fat' => -400,
      _ => 0,
    };
    final calorieTarget = (maintenance + goalOffset).clamp(1200, 8000);

    // Protein grams per kg scaled by goal, capped at 45% of total calories.
    final proteinPerKg = switch (normalizedGoal) {
      'lose_fat' => 2.0,
      'build_muscle' => 1.8,
      'gain_strength' || 'strength' => 1.7,
      _ => 1.6,
    };
    final maxProteinG = (calorieTarget * 0.45) / 4.0;
    final proteinTargetG = (weight * proteinPerKg)
        .clamp(40.0, maxProteinG)
        .round();

    // Fat target ~25-28% of total calories, respecting protein budget.
    final fatShare =
        (normalizedGoal == 'maintain' ||
            normalizedGoal == 'gain_strength' ||
            normalizedGoal == 'strength')
        ? 0.28
        : 0.25;
    final remainingAfterProtein = (calorieTarget - proteinTargetG * 4).clamp(
      0,
      calorieTarget,
    );
    final maxFatG = (remainingAfterProtein * 0.7) / 9.0;
    final minFatG = (weight * 0.6).clamp(20.0, maxFatG);
    final fatTargetG = ((calorieTarget * fatShare) / 9.0)
        .clamp(minFatG, maxFatG)
        .round();

    // Carbs fill the remaining calorie budget safely.
    final carbCalories =
        calorieTarget - (proteinTargetG * 4) - (fatTargetG * 9);
    final carbsTargetG = carbCalories > 0 ? (carbCalories / 4.0).round() : 0;

    return DailyNutritionTargets(
      bmr: bmr,
      maintenanceCalories: maintenance,
      calorieTarget: calorieTarget,
      proteinTargetG: proteinTargetG,
      carbsTargetG: carbsTargetG,
      fatTargetG: fatTargetG,
      weightKg: weight,
      goal: user?.goal,
    );
  }
}
