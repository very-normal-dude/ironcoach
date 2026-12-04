import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/stats.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/repositories/local_plan_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';

final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, WeeklySchedule>(
      WeeklyScheduleNotifier.new,
    );

/// Reactive Mon–Sun weekly workout schedule backed by [LocalPlanRepository].
class WeeklyScheduleNotifier extends Notifier<WeeklySchedule> {
  String? _loadedScope;

  @override
  WeeklySchedule build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    final scope = email ?? '_guest';
    _loadedScope = scope;

    final repo = ref.watch(localPlanRepositoryProvider);
    final sync = repo.loadSync(userScope: scope);
    if (sync != null) {
      return sync;
    }

    Future<void>.microtask(() => _hydrate(scope));
    return const WeeklySchedule();
  }

  Future<void> _hydrate(String scope) async {
    final loaded = await ref
        .read(localPlanRepositoryProvider)
        .loadSchedule(userScope: scope);
    if (_loadedScope != scope) return;
    state = loaded;
  }

  Future<void> _persist(WeeklySchedule updated) async {
    state = updated;
    await ref
        .read(localPlanRepositoryProvider)
        .saveSchedule(updated, userScope: _loadedScope);
  }

  /// Assigns a starter or custom [templateId] (or `null` for Rest Day) to [weekday] (`1`..`7`).
  Future<void> assignDay(int weekday, String? templateId) =>
      _persist(state.copyWithDay(weekday, templateId));

  /// Switches between [ScheduleMode.fixedWeek] and [ScheduleMode.rotation].
  Future<void> setMode(ScheduleMode mode) {
    if (state.mode == mode) return Future<void>.value();
    return _persist(state.copyWith(mode: mode));
  }

  /// Swaps the assignments of [weekdayA] and [weekdayB].
  Future<void> swapDays(int weekdayA, int weekdayB) {
    if (weekdayA == weekdayB) return Future<void>.value();
    return _persist(state.swapDays(weekdayA, weekdayB));
  }

  /// Auto-fills the 7-day schedule from a ready-made [WeeklyProgramPreset].
  Future<void> applyProgram(WeeklyProgramPreset program) =>
      _persist(state.applyProgram(program));

  /// Saves a custom routine and optionally assigns it to [assignToWeekday].
  Future<void> saveCustomTemplate(
    WorkoutTemplate template, {
    int? assignToWeekday,
  }) {
    var next = state.addCustomTemplate(template);
    if (assignToWeekday != null) {
      next = next.copyWithDay(assignToWeekday, template.id);
    }
    return _persist(next);
  }

  /// Deletes a custom routine and clears any day referencing it.
  Future<void> deleteCustomTemplate(String templateId) =>
      _persist(state.removeCustomTemplate(templateId));

  /// Replaces the entire schedule (e.g., after importing a validated JSON plan).
  Future<void> replaceSchedule(WeeklySchedule next) => _persist(next);
}

/// 365-day activity summary used for Home workout streak calculation.
final yearlyActivityProvider = FutureProvider<List<ActivityDay>>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <ActivityDay>[];
  }
  return ref.read(statsRepositoryProvider).getActivity(days: 365);
});

/// Reactive streak metrics honoring [settingsProvider] Streak Freeze setting.
final workoutStreakProvider = Provider<WorkoutStreakSummary>((ref) {
  final activity =
      ref.watch(yearlyActivityProvider).valueOrNull ?? const <ActivityDay>[];
  final settings = ref.watch(settingsProvider);

  return computeWorkoutStreakSummary(
    activity,
    streakFreezeEnabled: settings.streakFreezeEnabled,
    maxFreezeWeeks: settings.streakFreezeWeeks,
  );
});
