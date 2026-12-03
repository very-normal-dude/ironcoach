import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/active_workout_session.dart';

/// Abstract persistence contract for an in-progress [ActiveWorkoutSession].
abstract class ActiveWorkoutStore {
  Future<ActiveWorkoutSession?> loadSession({String? userScope});
  Future<void> saveSession(ActiveWorkoutSession session, {String? userScope});
  Future<void> clearSession({String? userScope});
}

/// Local [ActiveWorkoutStore] backed by `shared_preferences` and scoped per user.
class LocalActiveWorkoutRepository implements ActiveWorkoutStore {
  LocalActiveWorkoutRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKeyPrefix = 'iron_coach_active_workout_v1';

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String _key(String? userScope) {
    final clean = userScope?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return storageKeyPrefix;
    return '${storageKeyPrefix}_$clean';
  }

  ActiveWorkoutSession? loadSync({String? userScope}) {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return null;
    return _decode(raw);
  }

  @override
  Future<ActiveWorkoutSession?> loadSession({String? userScope}) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return null;
    return _decode(raw);
  }

  @override
  Future<void> saveSession(
    ActiveWorkoutSession session, {
    String? userScope,
  }) async {
    final prefs = await _getPrefs();
    await prefs.setString(_key(userScope), jsonEncode(session.toJson()));
  }

  @override
  Future<void> clearSession({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_key(userScope));
  }

  static ActiveWorkoutSession? _decode(String raw) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final session = ActiveWorkoutSession.fromJson(decoded);
      if (session.sessionId.isEmpty) return null;
      return session;
    } catch (_) {
      return null;
    }
  }
}

final localActiveWorkoutRepositoryProvider =
    Provider<LocalActiveWorkoutRepository>((ref) {
      return LocalActiveWorkoutRepository(
        prefs: ref.watch(sharedPreferencesProvider),
      );
    });
