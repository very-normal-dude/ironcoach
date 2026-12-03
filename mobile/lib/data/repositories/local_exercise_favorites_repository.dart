import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/exercise.dart';

/// Abstract persistence contract for favorite exercises.
abstract class ExerciseFavoritesStore {
  Future<List<Exercise>> listFavorites({String? userScope});
  Future<void> saveFavorites(List<Exercise> exercises, {String? userScope});
  Future<void> clearAll({String? userScope});
}

/// Local [ExerciseFavoritesStore] backed by `shared_preferences` and scoped
/// per user. Enforces deduplication by `exercise.id`.
class LocalExerciseFavoritesRepository implements ExerciseFavoritesStore {
  LocalExerciseFavoritesRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKeyPrefix = 'iron_coach_favorite_exercises_v1';

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String _key(String? userScope) {
    final clean = userScope?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return storageKeyPrefix;
    return '${storageKeyPrefix}_$clean';
  }

  /// Synchronously loads favorite exercises when [SharedPreferences] is
  /// already injected via `sharedPreferencesProvider`.
  List<Exercise>? loadSync({String? userScope}) {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <Exercise>[];
    return _decodeDeduplicated(raw);
  }

  @override
  Future<List<Exercise>> listFavorites({String? userScope}) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <Exercise>[];
    return _decodeDeduplicated(raw);
  }

  @override
  Future<void> saveFavorites(
    List<Exercise> exercises, {
    String? userScope,
  }) async {
    final prefs = await _getPrefs();
    final deduped = deduplicate(exercises);
    if (deduped.isEmpty) {
      await prefs.remove(_key(userScope));
      return;
    }
    await prefs.setString(
      _key(userScope),
      jsonEncode(deduped.map((e) => e.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> clearAll({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_key(userScope));
  }

  /// Removes duplicate exercises by `id`, preserving first-seen order.
  static List<Exercise> deduplicate(Iterable<Exercise> exercises) {
    final seen = <int>{};
    final result = <Exercise>[];
    for (final exercise in exercises) {
      if (exercise.id > 0 && seen.add(exercise.id)) {
        result.add(exercise);
      }
    }
    return List<Exercise>.unmodifiable(result);
  }

  static List<Exercise> _decodeDeduplicated(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .whereType<Map<String, dynamic>>()
          .map(Exercise.fromJson)
          .where((e) => e.id > 0 && e.name.trim().isNotEmpty);
      return deduplicate(parsed);
    } catch (_) {
      return const <Exercise>[];
    }
  }
}

final localExerciseFavoritesRepositoryProvider =
    Provider<LocalExerciseFavoritesRepository>((ref) {
      return LocalExerciseFavoritesRepository(
        prefs: ref.watch(sharedPreferencesProvider),
      );
    });
