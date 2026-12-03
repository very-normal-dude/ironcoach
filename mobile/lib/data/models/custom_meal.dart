import 'dart:math' as math;

import 'nutrition.dart';

/// User-defined reusable custom meal template persisted locally and kept
/// separate from historical daily food diary logs (`MealLog`).
class CustomMeal {
  const CustomMeal({
    required this.id,
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.createdAt,
    required this.updatedAt,
    this.backendFoodId,
  });

  final String id;
  final String name;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Optional ID of the private `/foods` snapshot corresponding to the current
  /// [name] and macro values. Cleared whenever the user edits the definition so
  /// historical diary entries are never retroactively altered.
  final int? backendFoodId;

  CustomMeal copyWith({
    String? id,
    String? name,
    double? calories,
    double? proteinG,
    double? carbsG,
    double? fatG,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? backendFoodId,
    bool clearBackendFoodId = false,
  }) {
    return CustomMeal(
      id: id ?? this.id,
      name: name ?? this.name,
      calories: calories ?? this.calories,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      fatG: fatG ?? this.fatG,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      backendFoodId: clearBackendFoodId
          ? null
          : (backendFoodId ?? this.backendFoodId),
    );
  }

  /// Converts this custom meal's per-serving nutrition into a backend
  /// `FoodCreate` (values per 100 g within OpenAPI bounds) plus the matching
  /// `baseQuantityG` for 1 serving so `(per100g * baseQuantityG / 100)`
  /// reproduces the exact meal totals.
  ({FoodCreate food, double baseQuantityG}) toBackendFoodSpec() {
    final maxRatio = <double>[
      1.0,
      calories / 900.0,
      proteinG / 100.0,
      carbsG / 100.0,
      fatG / 100.0,
    ].reduce(math.max);

    final scaleFactor = maxRatio <= 1.0
        ? 1.0
        : (maxRatio * 10).ceilToDouble() / 10.0;
    final baseQuantityG = double.parse(
      (100.0 * scaleFactor).clamp(1.0, 5000.0).toStringAsFixed(2),
    );

    double scalePer100(double value, double cap) {
      final scaled = (value / scaleFactor).clamp(0.0, cap);
      return double.parse(scaled.toStringAsFixed(4));
    }

    return (
      food: FoodCreate(
        name: name.trim(),
        calories: scalePer100(calories, 900.0),
        proteinG: scalePer100(proteinG, 100.0),
        carbsG: scalePer100(carbsG, 100.0),
        fatG: scalePer100(fatG, 100.0),
      ),
      baseQuantityG: baseQuantityG,
    );
  }

  /// Returns scaled macros for [servings] for UI preview only.
  Macros scaledForServings(double servings) {
    final safeServings = servings > 0 && servings.isFinite ? servings : 1.0;
    return Macros(
      calories: calories * safeServings,
      proteinG: proteinG * safeServings,
      carbsG: carbsG * safeServings,
      fatG: fatG * safeServings,
    );
  }

  factory CustomMeal.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return CustomMeal(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      calories: (json['calories'] as num?)?.toDouble() ?? 0.0,
      proteinG: (json['protein_g'] as num?)?.toDouble() ?? 0.0,
      carbsG: (json['carbs_g'] as num?)?.toDouble() ?? 0.0,
      fatG: (json['fat_g'] as num?)?.toDouble() ?? 0.0,
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
          now,
      updatedAt:
          DateTime.tryParse((json['updated_at'] as String?) ?? '')?.toUtc() ??
          now,
      backendFoodId: (json['backend_food_id'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      if (backendFoodId != null) 'backend_food_id': backendFoodId,
    };
  }
}
