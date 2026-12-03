import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/training_plan.dart';

/// Abstract weekly schedule & template plan store so `shared_preferences`
/// persistence can be swapped to a backend API later without touching UI.
abstract class PlanStore {
  Future<WeeklySchedule> loadSchedule({String? userScope});
  Future<void> saveSchedule(WeeklySchedule schedule, {String? userScope});
  Future<void> clearSchedule({String? userScope});
}

/// Local [PlanStore] backed by `shared_preferences`.
class LocalPlanRepository implements PlanStore {
  LocalPlanRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKeyPrefix = 'iron_coach_weekly_schedule_v1';

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String _key(String? userScope) {
    final clean = userScope?.trim();
    if (clean == null || clean.isEmpty) return storageKeyPrefix;
    return '${storageKeyPrefix}_$clean';
  }

  WeeklySchedule? loadSync({String? userScope}) {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const WeeklySchedule();
    try {
      return WeeklySchedule.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const WeeklySchedule();
    }
  }

  @override
  Future<WeeklySchedule> loadSchedule({String? userScope}) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const WeeklySchedule();
    try {
      return WeeklySchedule.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const WeeklySchedule();
    }
  }

  @override
  Future<void> saveSchedule(
    WeeklySchedule schedule, {
    String? userScope,
  }) async {
    final prefs = await _getPrefs();
    await prefs.setString(_key(userScope), jsonEncode(schedule.toJson()));
  }

  @override
  Future<void> clearSchedule({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_key(userScope));
  }
}

final localPlanRepositoryProvider = Provider<LocalPlanRepository>((ref) {
  return LocalPlanRepository(prefs: ref.watch(sharedPreferencesProvider));
});
