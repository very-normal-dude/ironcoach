/// Supported meal types defined by `docs/openapi.json`.
enum MealType {
  breakfast('breakfast'),
  lunch('lunch'),
  dinner('dinner'),
  snack('snack');

  const MealType(this.apiValue);

  final String apiValue;

  static MealType? tryParse(String? value) {
    if (value == null) return null;
    for (final type in MealType.values) {
      if (type.apiValue == value) {
        return type;
      }
    }
    return null;
  }
}

/// Calorie and macronutrient breakdown (`Macros` schema).
class Macros {
  const Macros({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory Macros.fromJson(Map<String, dynamic> json) {
    return Macros(
      calories: (json['calories'] as num).toDouble(),
      proteinG: (json['protein_g'] as num).toDouble(),
      carbsG: (json['carbs_g'] as num).toDouble(),
      fatG: (json['fat_g'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
    };
  }
}

/// Food item (`FoodOut` schema). Nutrition values are per 100 g.
class Food {
  const Food({
    required this.id,
    required this.name,
    this.nameAr,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.source,
  });

  final int id;
  final String name;
  final String? nameAr;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String source;

  /// Shows `nameAr` (falling back to `name`) in Arabic mode, and `name` in English mode.
  String displayName({required bool isArabic}) {
    if (isArabic && nameAr != null && nameAr!.trim().isNotEmpty) {
      return nameAr!;
    }
    return name;
  }

  factory Food.fromJson(Map<String, dynamic> json) {
    return Food(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      nameAr: json['name_ar'] as String?,
      calories: (json['calories'] as num).toDouble(),
      proteinG: (json['protein_g'] as num).toDouble(),
      carbsG: (json['carbs_g'] as num).toDouble(),
      fatG: (json['fat_g'] as num).toDouble(),
      source: json['source'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'name_ar': nameAr,
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'source': source,
    };
  }
}

/// Request payload for `POST /foods` (`FoodCreate`). Values are per 100 g.
class FoodCreate {
  const FoodCreate({
    required this.name,
    this.nameAr,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String name;
  final String? nameAr;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      if (nameAr != null) 'name_ar': nameAr,
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
    };
  }
}

/// Logged meal entry (`MealLogOut`).
///
/// Note: [nutrition] is already scaled by the backend to [quantityG].
class MealLog {
  const MealLog({
    required this.id,
    required this.date,
    this.mealType,
    required this.quantityG,
    required this.food,
    required this.nutrition,
  });

  final int id;
  final String date;
  final String? mealType;
  final double quantityG;
  final Food food;
  final Macros nutrition;

  MealType? get mealTypeEnum => MealType.tryParse(mealType);

  factory MealLog.fromJson(Map<String, dynamic> json) {
    return MealLog(
      id: (json['id'] as num).toInt(),
      date: json['date'] as String,
      mealType: json['meal_type'] as String?,
      quantityG: (json['quantity_g'] as num).toDouble(),
      food: Food.fromJson(json['food'] as Map<String, dynamic>),
      nutrition: Macros.fromJson(json['nutrition'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'date': date,
      'meal_type': mealType,
      'quantity_g': quantityG,
      'food': food.toJson(),
      'nutrition': nutrition.toJson(),
    };
  }
}

/// Request payload for `POST /meals` (`MealCreate`).
class MealCreate {
  const MealCreate({
    required this.foodId,
    required this.quantityG,
    this.date,
    this.mealType,
  });

  final int foodId;
  final double quantityG;
  final String? date;
  final String? mealType;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'food_id': foodId,
      'quantity_g': quantityG,
      if (date != null) 'date': date,
      if (mealType != null) 'meal_type': mealType,
    };
  }
}

/// All meal entries and totals for a single day (`GET /meals`, `DayMealsOut`).
class DayMeals {
  const DayMeals({
    required this.date,
    required this.totals,
    required this.entries,
    this.completeness = 'unknown',
    this.mealRevision,
  });

  final String date;
  final Macros totals;
  final List<MealLog> entries;
  final String completeness;
  final String? mealRevision;

  factory DayMeals.fromJson(Map<String, dynamic> json) {
    final rawEntries = (json['entries'] as List<dynamic>? ?? const <dynamic>[]);
    return DayMeals(
      date: json['date'] as String,
      totals: Macros.fromJson(json['totals'] as Map<String, dynamic>),
      completeness: json['completeness'] as String? ?? 'unknown',
      mealRevision: json['meal_revision'] as String?,
      entries: rawEntries
          .map((item) => MealLog.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'totals': totals.toJson(),
      'entries': entries.map((e) => e.toJson()).toList(growable: false),
    };
  }
}

/// Daily nutrition aggregate returned by `GET /stats/nutrition`.
class NutritionDay {
  const NutritionDay({
    required this.date,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.meals,
  });

  final String date;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final int meals;

  factory NutritionDay.fromJson(Map<String, dynamic> json) {
    return NutritionDay(
      date: json['date'] as String,
      calories: (json['calories'] as num).toDouble(),
      proteinG: (json['protein_g'] as num).toDouble(),
      carbsG: (json['carbs_g'] as num).toDouble(),
      fatG: (json['fat_g'] as num).toDouble(),
      meals: (json['meals'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'meals': meals,
    };
  }
}
