import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/custom_meal.dart';

/// Abstract persistence contract for saved custom meals so local storage can
/// be swapped to a remote endpoint later without touching UI code.
abstract class CustomMealStore {
  Future<List<CustomMeal>> listMeals({String? userScope});
  Future<void> saveMeal(CustomMeal meal, {String? userScope});
  Future<void> deleteMeal(String mealId, {String? userScope});
  Future<void> clearAll({String? userScope});
}

/// Local [CustomMealStore] backed by `shared_preferences` and scoped per user.
class LocalCustomMealRepository implements CustomMealStore {
  LocalCustomMealRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKeyPrefix = 'iron_coach_custom_meals_v1';
  static const int maxMeals = 200;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String _key(String? userScope) {
    final clean = userScope?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return storageKeyPrefix;
    return '${storageKeyPrefix}_$clean';
  }

  /// Synchronously loads saved meals when [SharedPreferences] is already
  /// injected (e.g. via `sharedPreferencesProvider`), avoiding startup flicker.
  List<CustomMeal>? loadSync({String? userScope}) {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <CustomMeal>[];
    return _decodeAndSort(raw);
  }

  @override
  Future<List<CustomMeal>> listMeals({String? userScope}) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <CustomMeal>[];
    return _decodeAndSort(raw);
  }

  @override
  Future<void> saveMeal(CustomMeal meal, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listMeals(userScope: userScope);
    final updated = <CustomMeal>[
      meal,
      ...existing.where((item) => item.id != meal.id),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final capped = updated.length <= maxMeals
        ? updated
        : updated.sublist(0, maxMeals);

    await prefs.setString(
      _key(userScope),
      jsonEncode(capped.map((m) => m.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> deleteMeal(String mealId, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listMeals(userScope: userScope);
    final remaining = existing
        .where((item) => item.id != mealId)
        .toList(growable: false);

    if (remaining.isEmpty) {
      await prefs.remove(_key(userScope));
      return;
    }

    await prefs.setString(
      _key(userScope),
      jsonEncode(remaining.map((m) => m.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> clearAll({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_key(userScope));
  }

  static List<CustomMeal> _decodeAndSort(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(CustomMeal.fromJson)
          .where(
            (m) =>
                m.id.isNotEmpty &&
                m.name.trim().isNotEmpty &&
                m.calories >= 0 &&
                m.proteinG >= 0 &&
                m.carbsG >= 0 &&
                m.fatG >= 0,
          )
          .toList(growable: false);
      final sorted = List<CustomMeal>.from(items)
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return sorted;
    } catch (_) {
      return const <CustomMeal>[];
    }
  }
}

final localCustomMealRepositoryProvider = Provider<LocalCustomMealRepository>((
  ref,
) {
  return LocalCustomMealRepository(prefs: ref.watch(sharedPreferencesProvider));
});
